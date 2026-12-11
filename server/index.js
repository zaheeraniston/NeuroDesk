'use strict';

const http = require('http');
const fs = require('fs');
const path = require('path');
const crypto = require('crypto');
const { WebSocketServer, WebSocket } = require('ws');

const PORT = parseInt(process.env.PORT || '8765', 10);
const MAX_BUFFER_BYTES = 768 * 1024; // Backpressure guard for real-time frames
const DATA_DIR = path.join(__dirname, 'data');
const ACCOUNTS_FILE = path.join(DATA_DIR, 'accounts.json');

if (!fs.existsSync(DATA_DIR)) {
  fs.mkdirSync(DATA_DIR, { recursive: true });
}

function loadAccounts() {
  try {
    if (fs.existsSync(ACCOUNTS_FILE)) {
      return JSON.parse(fs.readFileSync(ACCOUNTS_FILE, 'utf8'));
    }
  } catch {}
  return {};
}

function saveAccounts(accounts) {
  try {
    fs.writeFileSync(ACCOUNTS_FILE, JSON.stringify(accounts, null, 2), 'utf8');
  } catch {}
}

let accounts = loadAccounts();

/** @type {Map<string, { ws: WebSocket, deviceId: string, deviceName: string, platform: string, appVersion: string, screenWidth: number, screenHeight: number, connectedAt: number }>} */
const devices = new Map();

/** @type {Map<string, { sessionId: string, hostId: string, controllerId: string, status: 'pending' | 'active', requestedPermissions: object, grantedPermissions: object | null, createdAt: number, timeoutHandle?: NodeJS.Timeout }>} */
const sessions = new Map();

function sendJson(ws, payload) {
  if (ws && ws.readyState === WebSocket.OPEN) {
    ws.send(JSON.stringify(payload));
  }
}

function normalizeId(id) {
  return String(id || '').replace(/\s+/g, '').trim();
}

function hashPassword(password, salt = '') {
  return crypto.createHash('sha256').update(`${salt}:${password}`).digest('hex');
}

function endSession(sessionId, reason = 'Session ended', initiatorId = null) {
  const session = sessions.get(sessionId);
  if (!session) return;
  if (session.timeoutHandle) clearTimeout(session.timeoutHandle);
  sessions.delete(sessionId);

  const host = devices.get(session.hostId);
  const controller = devices.get(session.controllerId);

  if (host && host.ws.activeHostSessionId === sessionId) {
    host.ws.activeHostSessionId = null;
  }
  if (controller && controller.ws.activeControllerSessionId === sessionId) {
    controller.ws.activeControllerSessionId = null;
  }

  const msg = {
    type: 'session_ended',
    sessionId,
    reason,
    initiatorId,
  };

  if (host) sendJson(host.ws, msg);
  if (controller) sendJson(controller.ws, msg);
}

const server = http.createServer((req, res) => {
  res.setHeader('Access-Control-Allow-Origin', '*');
  if (req.url === '/health' || req.url === '/') {
    res.writeHead(200, { 'Content-Type': 'application/json' });
    res.end(
      JSON.stringify({
        status: 'ok',
        service: 'NeuroDesk Global Signaling & Relay Server',
        company: 'Neurex Technology',
        developer: 'Zaheer Abbas',
        onlineDevices: devices.size,
        activeSessions: Array.from(sessions.values()).filter((s) => s.status === 'active').length,
        uptimeSeconds: Math.floor(process.uptime()),
      })
    );
    return;
  }
  res.writeHead(404);
  res.end('Not Found');
});

const wss = new WebSocketServer({ server, maxPayload: 16 * 1024 * 1024 });

wss.on('connection', (ws) => {
  ws.isAlive = true;
  ws.deviceId = null;
  ws.activeHostSessionId = null;
  ws.activeControllerSessionId = null;

  ws.on('pong', () => {
    ws.isAlive = true;
  });

  ws.on('message', (data, isBinary) => {
    // Fast-path binary relay: screen frames from host -> controller
    if (isBinary) {
      const sessionId = ws.activeHostSessionId;
      if (!sessionId) return;
      const session = sessions.get(sessionId);
      if (!session || session.status !== 'active') return;
      if (!session.grantedPermissions?.viewScreen) return;

      const controller = devices.get(session.controllerId);
      if (!controller || controller.ws.readyState !== WebSocket.OPEN) return;
      if (controller.ws.bufferedAmount > MAX_BUFFER_BYTES) return;

      controller.ws.send(data, { binary: true });
      return;
    }

    let msg;
    try {
      msg = JSON.parse(data.toString('utf8'));
    } catch {
      return;
    }

    switch (msg.type) {
      case 'register': {
        const deviceId = normalizeId(msg.deviceId);
        if (!deviceId) {
          sendJson(ws, { type: 'error', message: 'Invalid deviceId' });
          return;
        }
        const existing = devices.get(deviceId);
        if (existing && existing.ws !== ws) {
          try {
            existing.ws.close(4000, 'Replaced by new connection');
          } catch {}
        }
        ws.deviceId = deviceId;
        devices.set(deviceId, {
          ws,
          deviceId,
          deviceName: String(msg.deviceName || 'Android Device').slice(0, 48),
          platform: String(msg.platform || 'android'),
          appVersion: String(msg.appVersion || '1.0.0'),
          screenWidth: Number(msg.screenWidth || 1080),
          screenHeight: Number(msg.screenHeight || 2400),
          connectedAt: Date.now(),
        });
        sendJson(ws, {
          type: 'registered',
          deviceId,
          serverTime: Date.now(),
        });
        break;
      }

      case 'check_status': {
        const ids = Array.isArray(msg.deviceIds) ? msg.deviceIds : [];
        const statuses = {};
        for (const rawId of ids.slice(0, 50)) {
          const id = normalizeId(rawId);
          const d = devices.get(id);
          statuses[id] = {
            online: Boolean(d && d.ws.readyState === WebSocket.OPEN),
            deviceName: d?.deviceName || null,
            platform: d?.platform || null,
            busy: Boolean(d?.ws.activeHostSessionId),
          };
        }
        sendJson(ws, { type: 'status_result', statuses });
        break;
      }

      case 'connect_request': {
        const requesterId = ws.deviceId || normalizeId(msg.requesterId);
        const targetId = normalizeId(msg.targetId);
        if (!requesterId || !targetId) {
          sendJson(ws, {
            type: 'connect_error',
            code: 'INVALID_ID',
            message: 'Please enter a valid 9-digit NeuroDesk ID.',
          });
          return;
        }
        if (requesterId === targetId) {
          sendJson(ws, {
            type: 'connect_error',
            code: 'SELF_CONNECT',
            message: 'Cannot connect to your own device ID.',
          });
          return;
        }
        const target = devices.get(targetId);
        if (!target || target.ws.readyState !== WebSocket.OPEN) {
          sendJson(ws, {
            type: 'connect_error',
            code: 'DEVICE_OFFLINE',
            message: 'Target device is offline or on a different relay server.',
          });
          return;
        }
        if (target.ws.activeHostSessionId) {
          sendJson(ws, {
            type: 'connect_error',
            code: 'DEVICE_BUSY',
            message: 'Target device is already in an active session.',
          });
          return;
        }

        const requester = devices.get(requesterId);
        const sessionId = crypto.randomUUID();
        const requestedPermissions = {
          viewScreen: Boolean(msg.requestedPermissions?.viewScreen ?? true),
          remoteControl: Boolean(msg.requestedPermissions?.remoteControl ?? true),
          navigationKeys: Boolean(msg.requestedPermissions?.navigationKeys ?? true),
          clipboard: Boolean(msg.requestedPermissions?.clipboard ?? true),
          fileTransfer: Boolean(msg.requestedPermissions?.fileTransfer ?? true),
          audio: Boolean(msg.requestedPermissions?.audio ?? true),
        };

        const timeoutHandle = setTimeout(() => {
          const pending = sessions.get(sessionId);
          if (pending && pending.status === 'pending') {
            sessions.delete(sessionId);
            const c = devices.get(pending.controllerId);
            const h = devices.get(pending.hostId);
            if (c) {
              sendJson(c.ws, {
                type: 'connect_rejected',
                sessionId,
                reason: 'Connection request timed out (no response).',
              });
            }
            if (h) {
              sendJson(h.ws, {
                type: 'incoming_timeout',
                sessionId,
              });
            }
          }
        }, 45000);

        sessions.set(sessionId, {
          sessionId,
          hostId: targetId,
          controllerId: requesterId,
          status: 'pending',
          requestedPermissions,
          grantedPermissions: null,
          createdAt: Date.now(),
          timeoutHandle,
        });

        sendJson(target.ws, {
          type: 'incoming_request',
          sessionId,
          requesterId,
          requesterName: requester?.deviceName || String(msg.requesterName || 'Remote Device'),
          passwordHash: msg.passwordHash || null,
          unattended: Boolean(msg.unattended),
          requestedPermissions,
        });

        sendJson(ws, {
          type: 'connect_pending',
          sessionId,
          targetId,
          targetName: target.deviceName,
        });
        break;
      }

      case 'connect_response': {
        const session = sessions.get(msg.sessionId);
        if (!session || session.status !== 'pending') return;
        if (ws.deviceId !== session.hostId) return;

        if (session.timeoutHandle) {
          clearTimeout(session.timeoutHandle);
          session.timeoutHandle = undefined;
        }

        const controller = devices.get(session.controllerId);
        const host = devices.get(session.hostId);

        if (!msg.accepted) {
          sessions.delete(session.sessionId);
          if (controller) {
            sendJson(controller.ws, {
              type: 'connect_rejected',
              sessionId: session.sessionId,
              reason: msg.reason || 'Connection declined by remote user.',
            });
          }
          return;
        }

        const granted = {
          viewScreen: Boolean(msg.grantedPermissions?.viewScreen),
          remoteControl: Boolean(msg.grantedPermissions?.remoteControl),
          navigationKeys: Boolean(msg.grantedPermissions?.navigationKeys),
          clipboard: Boolean(msg.grantedPermissions?.clipboard),
          fileTransfer: Boolean(msg.grantedPermissions?.fileTransfer ?? true),
          audio: Boolean(msg.grantedPermissions?.audio ?? true),
        };

        if (!granted.viewScreen) {
          sessions.delete(session.sessionId);
          if (controller) {
            sendJson(controller.ws, {
              type: 'connect_rejected',
              sessionId: session.sessionId,
              reason: 'Screen viewing permission was not granted.',
            });
          }
          return;
        }

        session.status = 'active';
        session.grantedPermissions = granted;
        if (host) host.ws.activeHostSessionId = session.sessionId;
        if (controller) controller.ws.activeControllerSessionId = session.sessionId;

        const startPayload = {
          type: 'session_started',
          sessionId: session.sessionId,
          hostId: session.hostId,
          hostName: host?.deviceName || 'Host Device',
          hostPlatform: host?.platform || 'android',
          controllerId: session.controllerId,
          controllerName: controller?.deviceName || 'Controller Device',
          grantedPermissions: granted,
          screenWidth: msg.screenWidth || host?.screenWidth || 1080,
          screenHeight: msg.screenHeight || host?.screenHeight || 2400,
        };

        if (host) sendJson(host.ws, startPayload);
        if (controller) sendJson(controller.ws, startPayload);
        break;
      }

      case 'control_event': {
        const session = sessions.get(msg.sessionId);
        if (!session || session.status !== 'active') return;
        if (ws.deviceId !== session.controllerId) return;

        const perms = session.grantedPermissions || {};
        const isNav = msg.action === 'global_action';
        if (isNav && !perms.navigationKeys && !perms.remoteControl) return;
        if (!isNav && !perms.remoteControl) return;

        const host = devices.get(session.hostId);
        if (host) sendJson(host.ws, msg);
        break;
      }

      case 'clipboard_sync': {
        const session = sessions.get(msg.sessionId);
        if (!session || session.status !== 'active') return;
        if (!session.grantedPermissions?.clipboard) return;

        const peerId = ws.deviceId === session.hostId ? session.controllerId : session.hostId;
        const peer = devices.get(peerId);
        if (peer) {
          sendJson(peer.ws, {
            type: 'clipboard_sync',
            sessionId: session.sessionId,
            text: msg.text ? String(msg.text).slice(0, 16384) : null,
            imageBase64: msg.imageBase64 ? String(msg.imageBase64).slice(0, 2 * 1024 * 1024) : null,
          });
        }
        break;
      }

      case 'chat_message': {
        const session = sessions.get(msg.sessionId);
        if (!session || session.status !== 'active') return;
        const peerId = ws.deviceId === session.hostId ? session.controllerId : session.hostId;
        const peer = devices.get(peerId);
        if (peer) {
          sendJson(peer.ws, {
            type: 'chat_message',
            sessionId: session.sessionId,
            senderId: ws.deviceId,
            senderName: devices.get(ws.deviceId)?.deviceName || 'Peer',
            text: String(msg.text || '').slice(0, 2000),
            timestamp: Date.now(),
          });
        }
        break;
      }

      case 'file_offer':
      case 'file_accept':
      case 'file_chunk':
      case 'file_complete':
      case 'file_cancel':
      case 'file_resume':
      case 'fs_command':
      case 'fs_response': {
        const session = sessions.get(msg.sessionId);
        if (!session || session.status !== 'active') return;
        if (!session.grantedPermissions?.fileTransfer) return;
        const peerId = ws.deviceId === session.hostId ? session.controllerId : session.hostId;
        const peer = devices.get(peerId);
        if (peer) {
          sendJson(peer.ws, { ...msg, senderId: ws.deviceId });
        }
        break;
      }

      case 'audio_packet': {
        const session = sessions.get(msg.sessionId);
        if (!session || session.status !== 'active') return;
        if (!session.grantedPermissions?.audio) return;
        const peerId = ws.deviceId === session.hostId ? session.controllerId : session.hostId;
        const peer = devices.get(peerId);
        if (peer) sendJson(peer.ws, msg);
        break;
      }

      case 'screen_metrics': {
        const session = sessions.get(msg.sessionId);
        if (!session || session.status !== 'active') return;
        if (ws.deviceId !== session.hostId) return;
        const controller = devices.get(session.controllerId);
        if (controller) {
          sendJson(controller.ws, {
            type: 'screen_metrics',
            sessionId: session.sessionId,
            screenWidth: msg.screenWidth,
            screenHeight: msg.screenHeight,
          });
        }
        break;
      }

      case 'session_end': {
        if (msg.sessionId) {
          endSession(msg.sessionId, msg.reason || 'Disconnected', ws.deviceId);
        }
        break;
      }

      // Account & Sync
      case 'auth_signup': {
        const email = String(msg.email || '').trim().toLowerCase();
        const password = String(msg.password || '');
        const username = String(msg.username || 'User').trim().slice(0, 32);
        if (!email.includes('@') || password.length < 6) {
          sendJson(ws, {
            type: 'auth_result',
            success: false,
            message: 'Enter a valid email and password (6+ chars).',
          });
          return;
        }
        if (accounts[email]) {
          sendJson(ws, {
            type: 'auth_result',
            success: false,
            message: 'Account already exists with this email.',
          });
          return;
        }
        const salt = crypto.randomBytes(8).toString('hex');
        accounts[email] = {
          email,
          username,
          salt,
          passwordHash: hashPassword(password, salt),
          savedDevices: [],
          createdAt: Date.now(),
        };
        saveAccounts(accounts);
        sendJson(ws, {
          type: 'auth_result',
          success: true,
          action: 'signup',
          user: { email, username, savedDevices: [] },
        });
        break;
      }

      case 'auth_login': {
        const email = String(msg.email || '').trim().toLowerCase();
        const password = String(msg.password || '');
        const acc = accounts[email];
        if (!acc || acc.passwordHash !== hashPassword(password, acc.salt)) {
          sendJson(ws, {
            type: 'auth_result',
            success: false,
            message: 'Invalid email or password.',
          });
          return;
        }
        sendJson(ws, {
          type: 'auth_result',
          success: true,
          action: 'login',
          user: {
            email: acc.email,
            username: acc.username,
            savedDevices: acc.savedDevices || [],
          },
        });
        break;
      }

      case 'auth_reset_password': {
        const email = String(msg.email || '').trim().toLowerCase();
        const newPassword = String(msg.newPassword || '');
        const acc = accounts[email];
        if (!acc || newPassword.length < 6) {
          sendJson(ws, {
            type: 'auth_result',
            success: false,
            message: 'Account not found or password too short.',
          });
          return;
        }
        acc.passwordHash = hashPassword(newPassword, acc.salt);
        saveAccounts(accounts);
        sendJson(ws, {
          type: 'auth_result',
          success: true,
          action: 'reset',
          message: 'Password updated successfully.',
        });
        break;
      }

      case 'sync_devices': {
        const email = String(msg.email || '').trim().toLowerCase();
        const acc = accounts[email];
        if (acc && Array.isArray(msg.savedDevices)) {
          acc.savedDevices = msg.savedDevices.slice(0, 100);
          saveAccounts(accounts);
          sendJson(ws, { type: 'sync_ack', count: acc.savedDevices.length });
        }
        break;
      }

      case 'ping': {
        sendJson(ws, { type: 'pong', t: msg.t, serverTime: Date.now() });
        break;
      }
    }
  });

  ws.on('close', () => {
    if (ws.activeHostSessionId) {
      endSession(ws.activeHostSessionId, 'Host device disconnected', ws.deviceId);
    }
    if (ws.activeControllerSessionId) {
      endSession(ws.activeControllerSessionId, 'Controller device disconnected', ws.deviceId);
    }
    if (ws.deviceId) {
      const current = devices.get(ws.deviceId);
      if (current && current.ws === ws) {
        devices.delete(ws.deviceId);
      }
    }
  });
});

const heartbeat = setInterval(() => {
  wss.clients.forEach((ws) => {
    if (ws.isAlive === false) {
      ws.terminate();
      return;
    }
    ws.isAlive = false;
    ws.ping();
  });
}, 25000);

wss.on('close', () => clearInterval(heartbeat));

server.listen(PORT, '0.0.0.0', () => {
  console.log(`NeuroDesk Global Signaling & Relay Server (Neurex Technology) listening on 0.0.0.0:${PORT}`);
});
