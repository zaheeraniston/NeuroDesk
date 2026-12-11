import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import '../models/session_models.dart';
import 'native_bridge.dart';

enum RelayStatus { disconnected, connecting, online }

class NeuroClient extends ChangeNotifier {
  static const String _prefDeviceId = 'neurodesk_device_id';
  static const String _prefDeviceName = 'neurodesk_device_name';
  static const String _prefServerUrl = 'neurodesk_server_url';
  static const String _prefRecentDevices = 'neurodesk_recent_devices';
  static const String _prefSavedDevices = 'neurodesk_saved_devices';
  static const String _prefSessionHistory = 'neurodesk_session_history';
  static const String _prefRecordingHistory = 'neurodesk_recording_history';
  static const String _prefQualityPreset = 'neurodesk_quality_preset';
  static const String _prefThemeMode = 'neurodesk_theme_mode';
  static const String _prefLanguage = 'neurodesk_language';
  static const String _prefUnattendedHash = 'neurodesk_unattended_hash';
  static const String _prefBlockIncoming = 'neurodesk_block_incoming';
  static const String _prefPrivacyMode = 'neurodesk_privacy_mode';
  static const String _prefTwoFactorPin = 'neurodesk_2fa_pin';
  static const String _prefUserAccount = 'neurodesk_user_account';
  static const String _prefSecurityLog = 'neurodesk_security_log';
  static const String _prefMouseSens = 'neurodesk_mouse_sens';

  final Uuid _uuid = const Uuid();

  String _deviceId = '';
  String _deviceName = 'Android Device';
  String _serverUrl = 'ws://192.168.1.100:8765';
  int _screenWidth = 1080;
  int _screenHeight = 2400;

  RelayStatus _relayStatus = RelayStatus.disconnected;
  String _networkType = 'Checking...';
  int _latencyMs = 0;
  int _bytesSent = 0;
  int _bytesReceived = 0;

  NativePermissionState _permissions = const NativePermissionState();
  StreamQualityPreset _qualityPreset = StreamQualityPreset.balanced;
  ThemeMode _themeMode = ThemeMode.dark;
  String _language = 'en';
  bool _adaptiveQuality = true;
  bool _clipboardEnabled = true;
  bool _audioMuted = false;
  InputControlMode _inputMode = InputControlMode.directTouch;
  double _mouseSensitivity = 1.2;

  // Security
  String? _unattendedPasswordHash;
  String? _twoFactorPin;
  bool _blockIncoming = false;
  bool _privacyMode = false;
  UserAccount? _userAccount;
  String? _authMessage;

  List<RecentDevice> _recentDevices = [];
  List<SavedDevice> _savedDevices = [];
  List<SessionHistoryEntry> _sessionHistory = [];
  List<RecordingEntry> _recordingHistory = [];
  List<String> _securityLog = [];

  ActiveSession? _activeSession;
  IncomingRequest? _pendingIncoming;
  bool _isConnectingOut = false;
  String? _outgoingTargetId;
  String? _lastError;
  String? _statusMessage;

  // In-session chat & files & recording
  final List<ChatMessage> _chatMessages = [];
  final List<FileTransferItem> _transfers = [];
  final Map<String, BytesBuilder> _incomingFileBuffers = {};
  final Map<String, FileTransferItem> _activeTransfersById = {};
  List<Map<String, dynamic>> _remoteFiles = [];
  String _remoteCurrentPath = '';
  bool _loadingRemoteFiles = false;

  bool _isRecording = false;
  bool _isRecordingPaused = false;
  int _recordedFrameCount = 0;
  int _recordingSeconds = 0;
  String? _recordingDirPath;

  final ValueNotifier<Uint8List?> latestFrame = ValueNotifier<Uint8List?>(null);
  int _fpsCounter = 0;
  int currentFps = 0;
  int lastFrameBytes = 0;
  int sessionElapsedSeconds = 0;

  WebSocketChannel? _channel;
  StreamSubscription? _wsSub;
  StreamSubscription<Uint8List>? _frameSub;
  StreamSubscription<String>? _nativeEventSub;
  StreamSubscription<List<ConnectivityResult>>? _connectivitySub;
  Timer? _reconnectTimer;
  Timer? _fpsTimer;
  Timer? _pingTimer;
  bool _disposed = false;

  // Getters
  String get deviceId => _deviceId;
  String get formattedDeviceId => formatId(_deviceId);
  String get deviceName => _deviceName;
  String get serverUrl => _serverUrl;
  RelayStatus get relayStatus => _relayStatus;
  String get networkType => _networkType;
  int get latencyMs => _latencyMs;
  int get bytesSent => _bytesSent;
  int get bytesReceived => _bytesReceived;
  NativePermissionState get permissions => _permissions;
  StreamQualityPreset get qualityPreset => _qualityPreset;
  ThemeMode get themeMode => _themeMode;
  String get language => _language;
  bool get adaptiveQuality => _adaptiveQuality;
  bool get clipboardEnabled => _clipboardEnabled;
  bool get audioMuted => _audioMuted;
  InputControlMode get inputMode => _inputMode;
  double get mouseSensitivity => _mouseSensitivity;

  bool get hasUnattendedPassword => _unattendedPasswordHash != null;
  bool get hasTwoFactorPin => _twoFactorPin != null;
  bool get blockIncoming => _blockIncoming;
  bool get privacyMode => _privacyMode;
  UserAccount? get userAccount => _userAccount;
  String? get authMessage => _authMessage;

  List<RecentDevice> get recentDevices => List.unmodifiable(_recentDevices);
  List<SavedDevice> get savedDevices => List.unmodifiable(_savedDevices);
  List<SessionHistoryEntry> get sessionHistory => List.unmodifiable(_sessionHistory);
  List<RecordingEntry> get recordingHistory => List.unmodifiable(_recordingHistory);
  List<String> get securityLog => List.unmodifiable(_securityLog);

  ActiveSession? get activeSession => _activeSession;
  IncomingRequest? get pendingIncoming => _pendingIncoming;
  bool get isConnectingOut => _isConnectingOut;
  String? get outgoingTargetId => _outgoingTargetId;
  String? get lastError => _lastError;
  String? get statusMessage => _statusMessage;

  List<ChatMessage> get chatMessages => List.unmodifiable(_chatMessages);
  List<FileTransferItem> get transfers => List.unmodifiable(_transfers);
  List<Map<String, dynamic>> get remoteFiles => List.unmodifiable(_remoteFiles);
  String get remoteCurrentPath => _remoteCurrentPath;
  bool get loadingRemoteFiles => _loadingRemoteFiles;

  bool get isRecording => _isRecording;
  bool get isRecordingPaused => _isRecordingPaused;
  int get recordedFrameCount => _recordedFrameCount;
  int get recordingSeconds => _recordingSeconds;

  String get networkQualityLabel {
    if (_relayStatus != RelayStatus.online) return 'Offline';
    if (_latencyMs <= 0) return 'Connected';
    if (_latencyMs < 70) return 'Excellent';
    if (_latencyMs < 150) return 'Good';
    if (_latencyMs < 280) return 'Fair';
    return 'Poor';
  }

  String get qrPayload {
    final encodedRelay = Uri.encodeComponent(_serverUrl);
    final encodedName = Uri.encodeComponent(_deviceName);
    return 'neurodesk://$_deviceId?relay=$encodedRelay&name=$encodedName';
  }

  static String formatId(String raw) {
    final clean = raw.replaceAll(RegExp(r'\s+'), '');
    if (clean.length != 9) return clean;
    return '${clean.substring(0, 3)} ${clean.substring(3, 6)} ${clean.substring(6, 9)}';
  }

  static String normalizeId(String raw) {
    return raw.replaceAll(RegExp(r'[^0-9]'), '');
  }

  static String sha256Text(String input) {
    return sha256.convert(utf8.encode(input)).toString();
  }

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();

    var id = prefs.getString(_prefDeviceId);
    if (id == null || id.length != 9) {
      final rng = Random.secure();
      final num = 100000000 + rng.nextInt(900000000);
      id = num.toString();
      await prefs.setString(_prefDeviceId, id);
    }
    _deviceId = id;

    final info = await NativeBridge.getDeviceInfo();
    final nativeName = info['deviceName'] as String?;
    _screenWidth = (info['screenWidth'] as int?) ?? 1080;
    _screenHeight = (info['screenHeight'] as int?) ?? 2400;

    _deviceName = prefs.getString(_prefDeviceName) ?? nativeName ?? 'Android Device';
    _serverUrl = prefs.getString(_prefServerUrl) ?? 'ws://192.168.1.100:8765';
    _unattendedPasswordHash = prefs.getString(_prefUnattendedHash);
    _twoFactorPin = prefs.getString(_prefTwoFactorPin);
    _blockIncoming = prefs.getBool(_prefBlockIncoming) ?? false;
    _privacyMode = prefs.getBool(_prefPrivacyMode) ?? false;
    _language = prefs.getString(_prefLanguage) ?? 'en';
    _mouseSensitivity = prefs.getDouble(_prefMouseSens) ?? 1.2;

    final themeIdx = prefs.getInt(_prefThemeMode) ?? ThemeMode.dark.index;
    _themeMode = ThemeMode.values[themeIdx.clamp(0, ThemeMode.values.length - 1)];

    final qualityIdx =
        prefs.getInt(_prefQualityPreset) ?? StreamQualityPreset.balanced.index;
    _qualityPreset = StreamQualityPreset.values[
        qualityIdx.clamp(0, StreamQualityPreset.values.length - 1)];
    await NativeBridge.setStreamQuality(_qualityPreset);

    _recentDevices = _decodeList(
      prefs.getString(_prefRecentDevices),
      (e) => RecentDevice.fromJson(e),
    );
    _savedDevices = _decodeList(
      prefs.getString(_prefSavedDevices),
      (e) => SavedDevice.fromJson(e),
    );
    _sessionHistory = _decodeList(
      prefs.getString(_prefSessionHistory),
      (e) => SessionHistoryEntry.fromJson(e),
    );
    _recordingHistory = _decodeList(
      prefs.getString(_prefRecordingHistory),
      (e) => RecordingEntry.fromJson(e),
    );
    _securityLog = prefs.getStringList(_prefSecurityLog) ?? [];

    final accJson = prefs.getString(_prefUserAccount);
    if (accJson != null) {
      try {
        _userAccount = UserAccount.fromJson(jsonDecode(accJson));
      } catch (_) {}
    }

    _nativeEventSub = NativeBridge.eventStream.listen((event) {
      if (event == 'capture_stopped' &&
          _activeSession?.role == SessionRole.host) {
        endActiveSession(reason: 'Screen sharing stopped by host');
      }
    });

    _connectivitySub = Connectivity().onConnectivityChanged.listen((results) {
      if (results.contains(ConnectivityResult.wifi)) {
        _networkType = 'Wi-Fi';
      } else if (results.contains(ConnectivityResult.mobile)) {
        _networkType = 'Mobile Data';
      } else if (results.contains(ConnectivityResult.ethernet)) {
        _networkType = 'Ethernet';
      } else {
        _networkType = 'Offline';
      }
      if (!results.contains(ConnectivityResult.none) &&
          _relayStatus == RelayStatus.disconnected) {
        connectRelay();
      }
      notifyListeners();
    });

    _fpsTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_activeSession != null) {
        currentFps = _fpsCounter;
        _fpsCounter = 0;
        sessionElapsedSeconds++;
        if (_isRecording && !_isRecordingPaused) {
          _recordingSeconds++;
        }
        notifyListeners();
      } else {
        _fpsCounter = 0;
        currentFps = 0;
        sessionElapsedSeconds = 0;
      }
    });

    await refreshPermissions();
    connectRelay();
  }

  List<T> _decodeList<T>(String? raw, T Function(Map<String, dynamic>) fromJson) {
    if (raw == null) return [];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list.map((e) => fromJson(e as Map<String, dynamic>)).toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> refreshPermissions() async {
    _permissions = await NativeBridge.checkPermissions();
    notifyListeners();
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    _themeMode = mode;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_prefThemeMode, mode.index);
    notifyListeners();
  }

  Future<void> setLanguage(String lang) async {
    _language = lang;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefLanguage, lang);
    notifyListeners();
  }

  void setInputMode(InputControlMode mode) {
    _inputMode = mode;
    notifyListeners();
  }

  Future<void> setMouseSensitivity(double val) async {
    _mouseSensitivity = val.clamp(0.5, 2.5);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_prefMouseSens, _mouseSensitivity);
    notifyListeners();
  }

  void setClipboardEnabled(bool enabled) {
    _clipboardEnabled = enabled;
    notifyListeners();
  }

  void toggleAudioMute() {
    _audioMuted = !_audioMuted;
    notifyListeners();
  }

  void setAdaptiveQuality(bool enabled) {
    _adaptiveQuality = enabled;
    notifyListeners();
  }

  Future<void> setUnattendedPassword(String? password) async {
    final prefs = await SharedPreferences.getInstance();
    if (password == null || password.isEmpty) {
      _unattendedPasswordHash = null;
      await prefs.remove(_prefUnattendedHash);
      _addSecurityLog('Unattended access password disabled');
    } else {
      _unattendedPasswordHash = sha256Text(password);
      await prefs.setString(_prefUnattendedHash, _unattendedPasswordHash!);
      _addSecurityLog('Unattended access password updated');
    }
    notifyListeners();
  }

  Future<void> setTwoFactorPin(String? pin) async {
    final prefs = await SharedPreferences.getInstance();
    if (pin == null || pin.isEmpty) {
      _twoFactorPin = null;
      await prefs.remove(_prefTwoFactorPin);
      _addSecurityLog('Two-factor PIN disabled');
    } else {
      _twoFactorPin = sha256Text(pin);
      await prefs.setString(_prefTwoFactorPin, _twoFactorPin!);
      _addSecurityLog('Two-factor PIN enabled');
    }
    notifyListeners();
  }

  bool verifyTwoFactorPin(String pin) =>
      _twoFactorPin == null || _twoFactorPin == sha256Text(pin);

  Future<void> setBlockIncoming(bool block) async {
    _blockIncoming = block;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefBlockIncoming, block);
    _addSecurityLog(block ? 'Incoming connections blocked' : 'Incoming connections allowed');
    notifyListeners();
  }

  Future<void> setPrivacyMode(bool enabled) async {
    _privacyMode = enabled;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefPrivacyMode, enabled);
    notifyListeners();
  }

  Future<void> _addSecurityLog(String entry) async {
    final ts = DateTime.now().toIso8601String().substring(0, 19).replaceFirst('T', ' ');
    _securityLog.insert(0, '[$ts] $entry');
    if (_securityLog.length > 40) {
      _securityLog = _securityLog.sublist(0, 40);
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_prefSecurityLog, _securityLog);
  }

  Future<void> updateDeviceName(String name) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;
    _deviceName = trimmed;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefDeviceName, trimmed);
    if (_relayStatus == RelayStatus.online) {
      _registerDevice();
    }
    notifyListeners();
  }

  Future<void> updateServerUrl(String url) async {
    final trimmed = url.trim();
    if (trimmed.isEmpty) return;
    _serverUrl = trimmed;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefServerUrl, trimmed);
    connectRelay();
    notifyListeners();
  }

  Future<void> updateQualityPreset(StreamQualityPreset preset) async {
    _qualityPreset = preset;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_prefQualityPreset, preset.index);
    await NativeBridge.setStreamQuality(preset);
    notifyListeners();
  }

  Future<void> clearCache() async {
    final base = await NativeBridge.getNeuroDeskDirectory();
    if (base != null) {
      final cacheDir = Directory('$base/cache');
      if (await cacheDir.exists()) {
        await cacheDir.delete(recursive: true);
      }
    }
    _bytesSent = 0;
    _bytesReceived = 0;
    notifyListeners();
  }

  void clearMessages() {
    _lastError = null;
    _statusMessage = null;
    _authMessage = null;
    notifyListeners();
  }

  void connectRelay() {
    _reconnectTimer?.cancel();
    _pingTimer?.cancel();
    _wsSub?.cancel();
    try {
      _channel?.sink.close();
    } catch (_) {}

    _relayStatus = RelayStatus.connecting;
    _lastError = null;
    notifyListeners();

    try {
      final uri = Uri.parse(_serverUrl);
      _channel = WebSocketChannel.connect(uri);
      _wsSub = _channel!.stream.listen(
        _onWsMessage,
        onError: (_) => _handleDisconnect('Relay connection error'),
        onDone: () => _handleDisconnect('Disconnected from relay'),
      );

      _registerDevice();
      _pingTimer = Timer.periodic(const Duration(seconds: 12), (_) {
        _sendJson({'type': 'ping', 't': DateTime.now().millisecondsSinceEpoch});
      });
    } catch (_) {
      _handleDisconnect('Invalid server URL');
    }
  }

  void _registerDevice() {
    _sendJson({
      'type': 'register',
      'deviceId': _deviceId,
      'deviceName': _deviceName,
      'platform': 'android',
      'appVersion': '1.0.0',
      'screenWidth': _screenWidth,
      'screenHeight': _screenHeight,
    });
  }

  void _handleDisconnect(String reason) {
    if (_disposed) return;
    _pingTimer?.cancel();
    _relayStatus = RelayStatus.disconnected;
    _isConnectingOut = false;

    if (_activeSession != null) {
      _cleanupLocalSession();
      _lastError = reason;
    }

    notifyListeners();
    _reconnectTimer?.cancel();
    _reconnectTimer = Timer(const Duration(seconds: 4), () {
      if (!_disposed && _relayStatus == RelayStatus.disconnected) {
        connectRelay();
      }
    });
  }

  void _onWsMessage(dynamic data) {
    if (data is Uint8List) {
      _bytesReceived += data.length;
      if (_activeSession?.role == SessionRole.controller) {
        latestFrame.value = data;
        lastFrameBytes = data.length;
        _fpsCounter++;
        if (_isRecording && !_isRecordingPaused && _recordingDirPath != null) {
          _saveRecordedFrame(data);
        }
      }
      return;
    }

    if (data is! String) return;
    _bytesReceived += data.length;

    Map<String, dynamic> msg;
    try {
      msg = jsonDecode(data) as Map<String, dynamic>;
    } catch (_) {
      return;
    }

    switch (msg['type']) {
      case 'pong':
        final t = msg['t'] as int?;
        if (t != null) {
          _latencyMs = (DateTime.now().millisecondsSinceEpoch - t).clamp(1, 9999);
          if (_adaptiveQuality &&
              _latencyMs > 350 &&
              _qualityPreset != StreamQualityPreset.dataSaver) {
            updateQualityPreset(StreamQualityPreset.dataSaver);
          }
          notifyListeners();
        }
        break;

      case 'registered':
        _relayStatus = RelayStatus.online;
        _lastError = null;
        refreshSavedDevicesStatus();
        notifyListeners();
        break;

      case 'status_result':
        final statuses = msg['statuses'] as Map<String, dynamic>? ?? {};
        _savedDevices = _savedDevices.map((d) {
          final st = statuses[d.deviceId] as Map<String, dynamic>?;
          if (st == null) return d;
          return d.copyWith(
            isOnline: st['online'] == true,
            platform: (st['platform'] as String?) ?? d.platform,
          );
        }).toList();
        notifyListeners();
        break;

      case 'connect_pending':
        _isConnectingOut = true;
        _outgoingTargetId = msg['targetId'] as String?;
        _statusMessage = 'Waiting for ${msg['targetName'] ?? 'peer'} to accept...';
        notifyListeners();
        break;

      case 'connect_error':
        _isConnectingOut = false;
        _outgoingTargetId = null;
        _lastError = msg['message'] as String? ?? 'Connection failed';
        notifyListeners();
        break;

      case 'connect_rejected':
        _isConnectingOut = false;
        _outgoingTargetId = null;
        _lastError = msg['reason'] as String? ?? 'Connection declined';
        notifyListeners();
        break;

      case 'incoming_timeout':
        if (_pendingIncoming?.sessionId == msg['sessionId']) {
          _pendingIncoming = null;
          notifyListeners();
        }
        break;

      case 'incoming_request':
        _handleIncomingRequest(msg);
        break;

      case 'session_started':
        _handleSessionStarted(msg);
        break;

      case 'control_event':
        _handleIncomingControlEvent(msg);
        break;

      case 'clipboard_sync':
        if (_clipboardEnabled &&
            _activeSession?.grantedPermissions.clipboard == true) {
          final text = msg['text'] as String?;
          if (text != null && text.isNotEmpty) {
            NativeBridge.setClipboard(text);
          }
        }
        break;

      case 'chat_message':
        _chatMessages.add(
          ChatMessage(
            senderId: msg['senderId'] as String? ?? '',
            senderName: msg['senderName'] as String? ?? 'Peer',
            text: msg['text'] as String? ?? '',
            timestamp: DateTime.fromMillisecondsSinceEpoch(
              (msg['timestamp'] as int?) ?? DateTime.now().millisecondsSinceEpoch,
            ),
            isMine: false,
          ),
        );
        notifyListeners();
        break;

      case 'file_offer':
        _handleFileOffer(msg);
        break;

      case 'file_chunk':
        _handleFileChunk(msg);
        break;

      case 'file_complete':
        _handleFileComplete(msg);
        break;

      case 'file_cancel':
        final tid = msg['transferId'] as String?;
        if (tid != null && _activeTransfersById.containsKey(tid)) {
          _activeTransfersById[tid]!.status = TransferStatus.cancelled;
          _incomingFileBuffers.remove(tid);
          notifyListeners();
        }
        break;

      case 'fs_command':
        _handleIncomingFsCommand(msg);
        break;

      case 'fs_response':
        _remoteCurrentPath = msg['path'] as String? ?? '';
        final items = msg['items'] as List<dynamic>? ?? [];
        _remoteFiles = items.map((e) => Map<String, dynamic>.from(e as Map)).toList();
        _loadingRemoteFiles = false;
        notifyListeners();
        break;

      case 'screen_metrics':
        if (_activeSession != null) {
          _activeSession = ActiveSession(
            sessionId: _activeSession!.sessionId,
            role: _activeSession!.role,
            peerId: _activeSession!.peerId,
            peerName: _activeSession!.peerName,
            peerPlatform: _activeSession!.peerPlatform,
            grantedPermissions: _activeSession!.grantedPermissions,
            screenWidth: (msg['screenWidth'] as int?) ?? _activeSession!.screenWidth,
            screenHeight: (msg['screenHeight'] as int?) ?? _activeSession!.screenHeight,
            startedAt: _activeSession!.startedAt,
          );
          notifyListeners();
        }
        break;

      case 'session_ended':
        final reason = msg['reason'] as String? ?? 'Session ended';
        _cleanupLocalSession();
        _statusMessage = reason;
        notifyListeners();
        break;

      case 'auth_result':
        _handleAuthResult(msg);
        break;
    }
  }

  void _handleIncomingRequest(Map<String, dynamic> msg) {
    final req = IncomingRequest.fromJson(msg);
    final isBlocked = _savedDevices.any(
      (d) => d.deviceId == req.requesterId && d.isBlocked,
    );
    if (_blockIncoming || isBlocked) {
      _sendJson({
        'type': 'connect_response',
        'sessionId': req.sessionId,
        'accepted': false,
        'reason': 'Target device is blocking incoming connections.',
      });
      _addSecurityLog('Blocked incoming request from ${req.requesterId}');
      return;
    }

    // Unattended password check
    if (req.unattended &&
        _unattendedPasswordHash != null &&
        req.passwordHash == _unattendedPasswordHash) {
      _addSecurityLog('Unattended access authorized for ${req.requesterId}');
      acceptIncomingRequest(req, req.requestedPermissions);
      return;
    }

    _pendingIncoming = req;
    notifyListeners();
  }

  Future<void> connectFromQr(String qrData) async {
    try {
      final uri = Uri.parse(qrData.trim());
      if (uri.scheme == 'neurodesk') {
        final targetId = normalizeId(uri.host);
        final relay = uri.queryParameters['relay'];
        if (relay != null && relay.isNotEmpty && relay != _serverUrl) {
          await updateServerUrl(relay);
          await Future.delayed(const Duration(milliseconds: 900));
        }
        await requestConnection(targetId: targetId);
        return;
      }
    } catch (_) {}
    final digits = normalizeId(qrData);
    if (digits.length == 9) {
      await requestConnection(targetId: digits);
    } else {
      _lastError = 'Invalid NeuroDesk QR code.';
      notifyListeners();
    }
  }

  Future<void> requestConnection({
    required String targetId,
    String? unattendedPassword,
    PermissionProfile permissions = const PermissionProfile(),
  }) async {
    final cleanId = normalizeId(targetId);
    if (cleanId.length != 9) {
      _lastError = 'Enter a valid 9-digit NeuroDesk ID.';
      notifyListeners();
      return;
    }
    if (_relayStatus != RelayStatus.online) {
      _lastError = 'Not connected to NeuroDesk Relay Server.';
      notifyListeners();
      return;
    }

    _lastError = null;
    _isConnectingOut = true;
    _outgoingTargetId = cleanId;
    _statusMessage = 'Sending connection request...';
    notifyListeners();

    _sendJson({
      'type': 'connect_request',
      'requesterId': _deviceId,
      'requesterName': _deviceName,
      'targetId': cleanId,
      'unattended': unattendedPassword != null && unattendedPassword.isNotEmpty,
      'passwordHash': unattendedPassword != null && unattendedPassword.isNotEmpty
          ? sha256Text(unattendedPassword)
          : null,
      'requestedPermissions': permissions.toJson(),
    });
  }

  void cancelOutgoingRequest() {
    _isConnectingOut = false;
    _outgoingTargetId = null;
    _statusMessage = null;
    notifyListeners();
  }

  Future<void> acceptIncomingRequest(
    IncomingRequest req,
    PermissionProfile granted,
  ) async {
    _pendingIncoming = null;
    notifyListeners();

    final captureGranted = await NativeBridge.requestScreenCapture();
    if (!captureGranted) {
      _sendJson({
        'type': 'connect_response',
        'sessionId': req.sessionId,
        'accepted': false,
        'reason': 'Host declined Android screen capture permission.',
      });
      _lastError = 'Screen capture permission is required to share your screen.';
      notifyListeners();
      return;
    }

    await NativeBridge.setStreamQuality(_qualityPreset);
    _addSecurityLog('Accepted session from ${req.requesterName} (${req.requesterId})');

    _sendJson({
      'type': 'connect_response',
      'sessionId': req.sessionId,
      'accepted': true,
      'grantedPermissions': granted.toJson(),
      'screenWidth': _screenWidth,
      'screenHeight': _screenHeight,
    });
  }

  void declineIncomingRequest(IncomingRequest req) {
    _pendingIncoming = null;
    _addSecurityLog('Declined session from ${req.requesterName} (${req.requesterId})');
    _sendJson({
      'type': 'connect_response',
      'sessionId': req.sessionId,
      'accepted': false,
      'reason': 'Connection declined by $_deviceName.',
    });
    notifyListeners();
  }

  void _handleSessionStarted(Map<String, dynamic> msg) {
    final sessionId = msg['sessionId'] as String? ?? '';
    final hostId = msg['hostId'] as String? ?? '';
    final controllerId = msg['controllerId'] as String? ?? '';
    final isHost = hostId == _deviceId;

    final peerId = isHost ? controllerId : hostId;
    final peerName = isHost
        ? (msg['controllerName'] as String? ?? 'Controller')
        : (msg['hostName'] as String? ?? 'Host Device');

    final granted = PermissionProfile.fromJson(
      msg['grantedPermissions'] as Map<String, dynamic>?,
    );

    _isConnectingOut = false;
    _outgoingTargetId = null;
    _lastError = null;
    _statusMessage = null;
    _chatMessages.clear();
    _remoteFiles.clear();
    latestFrame.value = null;
    sessionElapsedSeconds = 0;

    _activeSession = ActiveSession(
      sessionId: sessionId,
      role: isHost ? SessionRole.host : SessionRole.controller,
      peerId: peerId,
      peerName: peerName,
      peerPlatform: (msg['hostPlatform'] as String?) ?? 'android',
      grantedPermissions: granted,
      screenWidth: (msg['screenWidth'] as int?) ?? 1080,
      screenHeight: (msg['screenHeight'] as int?) ?? 2400,
      startedAt: DateTime.now(),
    );

    _recordRecentDevice(
      RecentDevice(
        deviceId: peerId,
        deviceName: peerName,
        lastConnectedAt: DateTime.now(),
        wasHost: isHost,
      ),
    );

    if (isHost) {
      _frameSub?.cancel();
      _frameSub = NativeBridge.frameStream.listen((bytes) {
        if (_activeSession?.role == SessionRole.host &&
            _channel != null &&
            _relayStatus == RelayStatus.online) {
          _bytesSent += bytes.length;
          _channel!.sink.add(bytes);
        }
      });
    }

    notifyListeners();
  }

  void _handleIncomingControlEvent(Map<String, dynamic> msg) {
    final session = _activeSession;
    if (session == null || session.role != SessionRole.host) return;

    final action = msg['action'] as String? ?? '';
    if (action == 'global_action') {
      if (!session.grantedPermissions.navigationKeys &&
          !session.grantedPermissions.remoteControl) {
        return;
      }
    } else if (!session.grantedPermissions.remoteControl) {
      return;
    }

    NativeBridge.performControl(msg);
  }

  // Remote Control Actions
  void sendTap(double normX, double normY) =>
      _sendControl({'action': 'tap', 'x': normX, 'y': normY});

  void sendDoubleTap(double normX, double normY) =>
      _sendControl({'action': 'double_tap', 'x': normX, 'y': normY});

  void sendLongPress(double normX, double normY) =>
      _sendControl({'action': 'long_press', 'x': normX, 'y': normY});

  void sendRightClick(double normX, double normY) =>
      _sendControl({'action': 'right_click', 'x': normX, 'y': normY});

  void sendSwipe(
    double startX,
    double startY,
    double endX,
    double endY, {
    int durationMs = 260,
  }) =>
      _sendControl({
        'action': 'swipe',
        'startX': startX,
        'startY': startY,
        'endX': endX,
        'endY': endY,
        'durationMs': durationMs,
      });

  void sendGlobalAction(String key) {
    final s = _activeSession;
    if (s == null || s.role != SessionRole.controller) return;
    if (!s.grantedPermissions.navigationKeys &&
        !s.grantedPermissions.remoteControl) {
      return;
    }
    _sendJson({
      'type': 'control_event',
      'sessionId': s.sessionId,
      'action': 'global_action',
      'key': key,
    });
  }

  void sendVolume(String direction) =>
      _sendControl({'action': 'volume', 'direction': direction});

  void sendTextInput(String text) =>
      _sendControl({'action': 'text_input', 'text': text});

  void _sendControl(Map<String, dynamic> data) {
    final s = _activeSession;
    if (s == null || s.role != SessionRole.controller) return;
    if (!s.grantedPermissions.remoteControl) return;
    _sendJson({
      'type': 'control_event',
      'sessionId': s.sessionId,
      ...data,
    });
  }

  // Chat
  void sendChatMessage(String text) {
    final s = _activeSession;
    final trimmed = text.trim();
    if (s == null || trimmed.isEmpty) return;
    _chatMessages.add(
      ChatMessage(
        senderId: _deviceId,
        senderName: _deviceName,
        text: trimmed,
        timestamp: DateTime.now(),
        isMine: true,
      ),
    );
    _sendJson({
      'type': 'chat_message',
      'sessionId': s.sessionId,
      'text': trimmed,
    });
    notifyListeners();
  }

  // Clipboard
  Future<void> syncClipboardToPeer() async {
    final s = _activeSession;
    if (s == null || !_clipboardEnabled || !s.grantedPermissions.clipboard) return;
    final text = await NativeBridge.getClipboard();
    if (text.isEmpty) return;
    _sendJson({
      'type': 'clipboard_sync',
      'sessionId': s.sessionId,
      'text': text,
    });
  }

  // Screenshots & Screen Recording
  Future<String?> captureScreenshot() async {
    final frame = latestFrame.value;
    if (frame == null) return null;
    final uri = await NativeBridge.saveScreenshotToGallery(
      frame,
      filename: 'NeuroDesk_${DateTime.now().millisecondsSinceEpoch}.jpg',
    );
    return uri;
  }

  Future<void> startRecording() async {
    if (_isRecording || _activeSession == null) return;
    final base = await NativeBridge.getNeuroDeskDirectory();
    if (base == null) return;
    final id = 'rec_${DateTime.now().millisecondsSinceEpoch}';
    final dir = Directory('$base/recordings/$id');
    await dir.create(recursive: true);

    _recordingDirPath = dir.path;
    _recordedFrameCount = 0;
    _recordingSeconds = 0;
    _isRecording = true;
    _isRecordingPaused = false;
    notifyListeners();
  }

  void togglePauseRecording() {
    if (!_isRecording) return;
    _isRecordingPaused = !_isRecordingPaused;
    notifyListeners();
  }

  Future<RecordingEntry?> stopAndSaveRecording() async {
    if (!_isRecording || _recordingDirPath == null) return null;
    final entry = RecordingEntry(
      id: _uuid.v4(),
      peerName: _activeSession?.peerName ?? 'Remote Device',
      folderPath: _recordingDirPath!,
      frameCount: _recordedFrameCount,
      durationSeconds: _recordingSeconds,
      createdAt: DateTime.now(),
    );
    _isRecording = false;
    _isRecordingPaused = false;
    _recordingDirPath = null;

    _recordingHistory.insert(0, entry);
    if (_recordingHistory.length > 30) {
      _recordingHistory = _recordingHistory.sublist(0, 30);
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _prefRecordingHistory,
      jsonEncode(_recordingHistory.map((e) => e.toJson()).toList()),
    );
    notifyListeners();
    return entry;
  }

  Future<void> _saveRecordedFrame(Uint8List bytes) async {
    final dirPath = _recordingDirPath;
    if (dirPath == null) return;
    final idx = _recordedFrameCount++;
    final file = File('$dirPath/frame_${idx.toString().padLeft(5, '0')}.jpg');
    await file.writeAsBytes(bytes, flush: false);
  }

  // File Transfer (Chunked)
  Future<void> sendFile(File file) async {
    final s = _activeSession;
    if (s == null || !s.grantedPermissions.fileTransfer) return;
    final stat = await file.stat();
    final name = file.uri.pathSegments.last;
    final transferId = _uuid.v4();

    final item = FileTransferItem(
      transferId: transferId,
      fileName: name,
      fileSize: stat.size,
      isUpload: true,
      status: TransferStatus.transferring,
      localPath: file.path,
      timestamp: DateTime.now(),
    );
    _transfers.insert(0, item);
    _activeTransfersById[transferId] = item;
    notifyListeners();

    _sendJson({
      'type': 'file_offer',
      'sessionId': s.sessionId,
      'transferId': transferId,
      'fileName': name,
      'fileSize': stat.size,
    });

    const chunkSize = 48 * 1024;
    final raf = await file.open();
    final sw = Stopwatch()..start();
    try {
      int offset = 0;
      while (offset < stat.size) {
        if (item.status == TransferStatus.cancelled || _activeSession == null) {
          _sendJson({
            'type': 'file_cancel',
            'sessionId': s.sessionId,
            'transferId': transferId,
          });
          await raf.close();
          return;
        }
        final bytes = await raf.read(chunkSize);
        if (bytes.isEmpty) break;
        offset += bytes.length;
        item.bytesTransferred = offset;
        final secs = sw.elapsedMilliseconds / 1000.0;
        item.speedBytesPerSec = secs > 0 ? offset / secs : 0;

        _sendJson({
          'type': 'file_chunk',
          'sessionId': s.sessionId,
          'transferId': transferId,
          'data': base64Encode(bytes),
        });
        notifyListeners();
        await Future.delayed(const Duration(milliseconds: 12));
      }
      item.status = TransferStatus.completed;
      _sendJson({
        'type': 'file_complete',
        'sessionId': s.sessionId,
        'transferId': transferId,
      });
    } catch (_) {
      item.status = TransferStatus.failed;
    } finally {
      await raf.close();
      notifyListeners();
    }
  }

  void cancelTransfer(String transferId) {
    final item = _activeTransfersById[transferId];
    if (item != null) {
      item.status = TransferStatus.cancelled;
      if (_activeSession != null) {
        _sendJson({
          'type': 'file_cancel',
          'sessionId': _activeSession!.sessionId,
          'transferId': transferId,
        });
      }
      notifyListeners();
    }
  }

  void _handleFileOffer(Map<String, dynamic> msg) {
    final tid = msg['transferId'] as String? ?? _uuid.v4();
    final item = FileTransferItem(
      transferId: tid,
      fileName: msg['fileName'] as String? ?? 'file.bin',
      fileSize: (msg['fileSize'] as int?) ?? 0,
      isUpload: false,
      status: TransferStatus.transferring,
      timestamp: DateTime.now(),
    );
    _transfers.insert(0, item);
    _activeTransfersById[tid] = item;
    _incomingFileBuffers[tid] = BytesBuilder();
    notifyListeners();
  }

  void _handleFileChunk(Map<String, dynamic> msg) {
    final tid = msg['transferId'] as String?;
    if (tid == null) return;
    final item = _activeTransfersById[tid];
    final buf = _incomingFileBuffers[tid];
    if (item == null || buf == null) return;
    final raw = base64Decode(msg['data'] as String? ?? '');
    buf.add(raw);
    item.bytesTransferred = buf.length;
    notifyListeners();
  }

  Future<void> _handleFileComplete(Map<String, dynamic> msg) async {
    final tid = msg['transferId'] as String?;
    if (tid == null) return;
    final item = _activeTransfersById[tid];
    final buf = _incomingFileBuffers.remove(tid);
    if (item == null || buf == null) return;

    final base = await NativeBridge.getNeuroDeskDirectory();
    if (base != null) {
      final dlDir = Directory('$base/Downloads');
      await dlDir.create(recursive: true);
      final outFile = File('${dlDir.path}/${item.fileName}');
      await outFile.writeAsBytes(buf.takeBytes());
      item.localPath = outFile.path;
    }
    item.status = TransferStatus.completed;
    notifyListeners();
  }

  // Remote File Manager RPC
  void requestRemoteFiles([String path = '']) {
    final s = _activeSession;
    if (s == null) return;
    _loadingRemoteFiles = true;
    notifyListeners();
    _sendJson({
      'type': 'fs_command',
      'sessionId': s.sessionId,
      'op': 'list',
      'path': path,
    });
  }

  void sendRemoteFsOp(String op, {String path = '', String target = ''}) {
    final s = _activeSession;
    if (s == null) return;
    _sendJson({
      'type': 'fs_command',
      'sessionId': s.sessionId,
      'op': op,
      'path': path,
      'target': target,
    });
  }

  Future<void> _handleIncomingFsCommand(Map<String, dynamic> msg) async {
    final s = _activeSession;
    if (s == null || !s.grantedPermissions.fileTransfer) return;
    final base = await NativeBridge.getNeuroDeskDirectory();
    if (base == null) return;
    final rootDir = Directory(base);
    if (!await rootDir.exists()) await rootDir.create(recursive: true);

    final op = msg['op'] as String? ?? 'list';
    final relPath = (msg['path'] as String? ?? '').replaceAll('..', '');
    final targetPath = (msg['target'] as String? ?? '').replaceAll('..', '');
    final resolved = relPath.isEmpty ? rootDir.path : '${rootDir.path}/$relPath';

    try {
      if (op == 'mkdir') {
        await Directory(resolved).create(recursive: true);
      } else if (op == 'delete') {
        final f = File(resolved);
        final d = Directory(resolved);
        if (await f.exists()) {
          await f.delete();
        } else if (await d.exists()) {
          await d.delete(recursive: true);
        }
      } else if (op == 'rename' && targetPath.isNotEmpty) {
        final newPath = '${rootDir.path}/$targetPath';
        final f = File(resolved);
        final d = Directory(resolved);
        if (await f.exists()) {
          await f.rename(newPath);
        } else if (await d.exists()) {
          await d.rename(newPath);
        }
      }
    } catch (_) {}

    final listDir = Directory(op == 'list' ? resolved : rootDir.path);
    final items = <Map<String, dynamic>>[];
    if (await listDir.exists()) {
      await for (final entity in listDir.list()) {
        final stat = await entity.stat();
        items.add({
          'name': entity.uri.pathSegments.where((e) => e.isNotEmpty).last,
          'isDir': entity is Directory,
          'size': stat.size,
        });
      }
    }
    _sendJson({
      'type': 'fs_response',
      'sessionId': s.sessionId,
      'path': relPath,
      'items': items,
    });
  }

  // Address Book & Device Management
  Future<void> saveDevice(SavedDevice device) async {
    _savedDevices.removeWhere((d) => d.deviceId == device.deviceId);
    _savedDevices.insert(0, device);
    await _persistSavedDevices();
    refreshSavedDevicesStatus();
    notifyListeners();
  }

  Future<void> deleteSavedDevice(String deviceId) async {
    _savedDevices.removeWhere((d) => d.deviceId == deviceId);
    await _persistSavedDevices();
    notifyListeners();
  }

  void refreshSavedDevicesStatus() {
    if (_relayStatus != RelayStatus.online || _savedDevices.isEmpty) return;
    _sendJson({
      'type': 'check_status',
      'deviceIds': _savedDevices.map((e) => e.deviceId).toList(),
    });
  }

  Future<void> _persistSavedDevices() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _prefSavedDevices,
      jsonEncode(_savedDevices.map((e) => e.toJson()).toList()),
    );
    if (_userAccount != null && _relayStatus == RelayStatus.online) {
      _sendJson({
        'type': 'sync_devices',
        'email': _userAccount!.email,
        'savedDevices': _savedDevices.map((e) => e.toJson()).toList(),
      });
    }
  }

  // Account Management
  void signUp(String email, String username, String password) {
    _authMessage = null;
    _sendJson({
      'type': 'auth_signup',
      'email': email,
      'username': username,
      'password': password,
    });
  }

  void login(String email, String password) {
    _authMessage = null;
    _sendJson({
      'type': 'auth_login',
      'email': email,
      'password': password,
    });
  }

  void resetPassword(String email, String newPassword) {
    _authMessage = null;
    _sendJson({
      'type': 'auth_reset_password',
      'email': email,
      'newPassword': newPassword,
    });
  }

  Future<void> logout() async {
    _userAccount = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_prefUserAccount);
    _addSecurityLog('Logged out of account');
    notifyListeners();
  }

  Future<void> _handleAuthResult(Map<String, dynamic> msg) async {
    if (msg['success'] == true && msg['user'] != null) {
      _userAccount = UserAccount.fromJson(msg['user'] as Map<String, dynamic>);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefUserAccount, jsonEncode(_userAccount!.toJson()));
      _authMessage = 'Signed in as ${_userAccount!.username}';
      _addSecurityLog('Account login: ${_userAccount!.email}');
    } else {
      _authMessage = msg['message'] as String? ?? 'Authentication update';
    }
    notifyListeners();
  }

  Future<void> endActiveSession({String reason = 'Session ended by user'}) async {
    final s = _activeSession;
    if (s != null) {
      if (_isRecording) {
        await stopAndSaveRecording();
      }
      _sendJson({
        'type': 'session_end',
        'sessionId': s.sessionId,
        'reason': reason,
      });
      final entry = SessionHistoryEntry(
        sessionId: s.sessionId,
        peerId: s.peerId,
        peerName: s.peerName,
        role: s.role,
        startedAt: s.startedAt,
        durationSeconds: sessionElapsedSeconds,
        wasRecorded: _recordedFrameCount > 0,
      );
      _sessionHistory.insert(0, entry);
      if (_sessionHistory.length > 40) {
        _sessionHistory = _sessionHistory.sublist(0, 40);
      }
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _prefSessionHistory,
        jsonEncode(_sessionHistory.map((e) => e.toJson()).toList()),
      );
    }
    await _cleanupLocalSession();
    notifyListeners();
  }

  Future<void> _cleanupLocalSession() async {
    final wasHost = _activeSession?.role == SessionRole.host;
    _activeSession = null;
    latestFrame.value = null;
    await _frameSub?.cancel();
    _frameSub = null;
    if (wasHost) {
      await NativeBridge.stopScreenCapture();
    }
  }

  Future<void> _recordRecentDevice(RecentDevice device) async {
    _recentDevices.removeWhere((d) => d.deviceId == device.deviceId);
    _recentDevices.insert(0, device);
    if (_recentDevices.length > 12) {
      _recentDevices = _recentDevices.sublist(0, 12);
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _prefRecentDevices,
      jsonEncode(_recentDevices.map((e) => e.toJson()).toList()),
    );
  }

  void _sendJson(Map<String, dynamic> payload) {
    if (_channel == null) return;
    try {
      final encoded = jsonEncode(payload);
      _bytesSent += encoded.length;
      _channel!.sink.add(encoded);
    } catch (_) {}
  }

  @override
  void dispose() {
    _disposed = true;
    _reconnectTimer?.cancel();
    _fpsTimer?.cancel();
    _pingTimer?.cancel();
    _wsSub?.cancel();
    _frameSub?.cancel();
    _nativeEventSub?.cancel();
    _connectivitySub?.cancel();
    _channel?.sink.close();
    latestFrame.dispose();
    super.dispose();
  }
}
