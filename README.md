<div align="center">
  <img src="app/assets/images/neurodesk_icon.png" alt="NeuroDesk Logo" width="110" />
  <h1>NeuroDesk</h1>
  <p><strong>Low-Latency Mobile-to-Mobile Remote Desktop &amp; Screen Control</strong></p>
  <p>
    Built by <strong>Zaheer Abbas</strong> &bull; <strong>Neurex Technology</strong>
  </p>
</div>

---

## Overview

**NeuroDesk** is a modern, consent-first remote desktop and screen-control application for Android (built with **Flutter** + **Native Kotlin Android Services** + a **Node.js WebSocket Signaling &amp; Relay Server**).

Just like AnyDesk on desktop, NeuroDesk lets one mobile device connect to another over **any Wi-Fi, 4G/5G mobile network, or public relay**, view its live screen, and control it—**strictly with explicit per-session user permission**.

---

## Architecture

```text
┌──────────────────────────┐        WSS / WS         ┌──────────────────────────────┐        WSS / WS         ┌──────────────────────────┐
│   Controller Device      │ ──────────────────────► │  NeuroDesk Relay Server      │ ◄────────────────────── │      Host Device         │
│  (Flutter Remote Viewer) │ ◄────────────────────── │  (Node.js + ws, Port 8765)   │ ──────────────────────► │  MediaProjection Stream  │
│  Touch / Mouse / Keys    │   Binary JPEG + JSON    │  Auth, Signaling & Backpress │   Binary JPEG + JSON    │  Accessibility Gestures  │
└──────────────────────────┘                         └──────────────────────────────┘                         └──────────────────────────┘
```

1. **Explicit Consent Gate:** Every incoming connection triggers an interactive consent dialog on the host device where the user toggles individual permissions (`View Screen`, `Touch & Gestures`, `Navigation Keys`, `Clipboard Sync`, `File Transfer`, `Audio`).
2. **Android System Enforcement:** Screen capture only starts after Android's `MediaProjection` system prompt is approved, and remote gestures only run if `NeuroAccessibilityService` is explicitly enabled by the user.
3. **Instant Kill-Switch:** A persistent foreground notification displays active session status with a one-tap **Disconnect** button.

---

## Key Features

- **Device Addressing &amp; QR Connect**
  - Unique 9-digit **NeuroDesk ID** (`XXX XXX XXX`) with one-tap copy
  - **QR Code Generator &amp; Scanner** (embeds both Device ID and active Relay URL for cross-network pairing)
  - Optional **Unattended Access Password** (SHA-256) &amp; 45-second connection timeout
- **Remote Screen Viewing &amp; Control**
  - Live `MediaProjection` screen streaming with adaptive quality presets (`Data Saver`, `Balanced`, `Ultra Crisp`, `Low Latency`)
  - **Direct Touch Mode** &amp; **Touchpad + Virtual Mouse Cursor Mode** with adjustable sensitivity
  - Pinch-to-Zoom, Fullscreen mode, Portrait/Landscape rotation, Fit/Original resolution
  - Virtual Keyboard, text injection, and quick shortcuts (`Ctrl+C`, `Ctrl+V`, `Ctrl+Alt+Del`, `Win`, `F1–F12`)
  - System navigation actions (`Back`, `Home`, `Recents`, `Notifications`, `Lock Screen`, `Power Menu`, `Volume +/-/Mute`)
- **File Transfer, Chat &amp; Media**
  - Chunked multi-file transfer with live progress, speed, cancel, and history
  - Local &amp; Remote File Manager (`Create Folder`, `Delete`, `Browse`)
  - One-tap **Screenshot Capture** saved directly to Android Gallery (`Pictures/NeuroDesk`)
  - **Screen Recording** (Start / Pause / Stop / Save) &amp; recording history
  - Two-way **Clipboard Sync** and **In-Session Text Chat**
- **Address Book, Security &amp; Customization**
  - Saved Devices with groups (`Personal`, `Work`, `Clients`), favorites, search, live online/offline status, and **Whitelist / Blacklist** controls
  - 2FA Security PIN, Block Incoming Connections toggle, Screen Privacy Mode, and Security Log
  - User Account (Sign Up, Login, Password Reset, Cloud Device Sync)
  - **Dark / Light / System Theme** &amp; **English / Hindi** language support

---

## Project Structure

```text
Neuro Desk/
├── app/                          # Flutter Android & Web application
│   ├── android/app/src/main/kotlin/com/neurex/neurodesk/
│   │   ├── MainActivity.kt               # MethodChannel & EventChannel bridge, MediaStore, File Picker
│   │   ├── ScreenCaptureService.kt       # MediaProjection + VirtualDisplay JPEG streamer
│   │   └── NeuroAccessibilityService.kt  # Accessibility gesture & global action dispatcher
│   ├── lib/
│   │   ├── models/session_models.dart    # Session, device, permission, transfer & history models
│   │   ├── services/neuro_client.dart    # WebSocket client, security, file transfer & state engine
│   │   ├── services/native_bridge.dart   # Platform channel wrapper
│   │   ├── screens/                      # Home, Devices, Activity, RemoteViewer, Permissions, Settings, QR
│   │   ├── widgets/                      # Incoming connection consent dialog
│   │   └── theme/neuro_theme.dart        # Dark & Light design system
│   └── assets/images/neurodesk_icon.png  # App icon & brand mark
└── server/                       # Global Node.js WebSocket signaling & relay server
    ├── index.js                  # Device registry, session routing, binary frame relay, auth & sync
    ├── Dockerfile                # Container deployment config
    ├── render.yaml               # One-click Render deployment config
    └── DEPLOY_GLOBAL.md          # Guide for connecting across any Wi-Fi / 4G / 5G network
```

---

## Getting Started

### 1. Start the Signaling &amp; Relay Server

```bash
cd server
npm install
npm start
```

The server listens on port `8765` with a health endpoint at `http://localhost:8765/health`.

#### Connect from Any Wi-Fi / Mobile Data (Global Access)
To connect devices on different networks, expose the relay with a public `wss://` endpoint:
- **Quick Tunnel:** `npx cloudflared tunnel --url http://localhost:8765` (replace `https://` with `wss://` in **Settings &rarr; Relay WebSocket Endpoint**).
- **Cloud Hosting:** Deploy `server/` to Render, Railway, or Fly.io using the included `render.yaml` or `Dockerfile`. See [server/DEPLOY_GLOBAL.md](server/DEPLOY_GLOBAL.md) for details.

### 2. Run or Build the Flutter App

```bash
cd app
flutter pub get
flutter build apk --debug
```

Install the generated APK on two Android devices, enable **Accessibility Service** and **Notifications** in the app's **Permissions &amp; Services** screen on the host device, and connect using the 9-digit NeuroDesk ID or QR code.

---

## Credits

- **Organization:** Neurex Technology
- **Lead Developer:** Zaheer Abbas
