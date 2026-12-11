class PermissionProfile {
  final bool viewScreen;
  final bool remoteControl;
  final bool navigationKeys;
  final bool clipboard;
  final bool fileTransfer;
  final bool audio;

  const PermissionProfile({
    this.viewScreen = true,
    this.remoteControl = true,
    this.navigationKeys = true,
    this.clipboard = true,
    this.fileTransfer = true,
    this.audio = true,
  });

  factory PermissionProfile.fromJson(Map<String, dynamic>? json) {
    if (json == null) return const PermissionProfile();
    return PermissionProfile(
      viewScreen: json['viewScreen'] == true,
      remoteControl: json['remoteControl'] == true,
      navigationKeys: json['navigationKeys'] == true,
      clipboard: json['clipboard'] == true,
      fileTransfer: json['fileTransfer'] ?? true,
      audio: json['audio'] ?? true,
    );
  }

  Map<String, dynamic> toJson() => {
        'viewScreen': viewScreen,
        'remoteControl': remoteControl,
        'navigationKeys': navigationKeys,
        'clipboard': clipboard,
        'fileTransfer': fileTransfer,
        'audio': audio,
      };
}

class IncomingRequest {
  final String sessionId;
  final String requesterId;
  final String requesterName;
  final String? passwordHash;
  final bool unattended;
  final PermissionProfile requestedPermissions;

  const IncomingRequest({
    required this.sessionId,
    required this.requesterId,
    required this.requesterName,
    this.passwordHash,
    this.unattended = false,
    required this.requestedPermissions,
  });

  factory IncomingRequest.fromJson(Map<String, dynamic> json) {
    return IncomingRequest(
      sessionId: json['sessionId'] as String? ?? '',
      requesterId: json['requesterId'] as String? ?? '',
      requesterName: json['requesterName'] as String? ?? 'Remote Device',
      passwordHash: json['passwordHash'] as String?,
      unattended: json['unattended'] == true,
      requestedPermissions: PermissionProfile.fromJson(
        json['requestedPermissions'] as Map<String, dynamic>?,
      ),
    );
  }
}

enum SessionRole { host, controller }

class ActiveSession {
  final String sessionId;
  final SessionRole role;
  final String peerId;
  final String peerName;
  final String peerPlatform;
  final PermissionProfile grantedPermissions;
  final int screenWidth;
  final int screenHeight;
  final DateTime startedAt;

  const ActiveSession({
    required this.sessionId,
    required this.role,
    required this.peerId,
    required this.peerName,
    this.peerPlatform = 'android',
    required this.grantedPermissions,
    required this.screenWidth,
    required this.screenHeight,
    required this.startedAt,
  });
}

class RecentDevice {
  final String deviceId;
  final String deviceName;
  final DateTime lastConnectedAt;
  final bool wasHost;

  const RecentDevice({
    required this.deviceId,
    required this.deviceName,
    required this.lastConnectedAt,
    required this.wasHost,
  });

  factory RecentDevice.fromJson(Map<String, dynamic> json) {
    return RecentDevice(
      deviceId: json['deviceId'] as String? ?? '',
      deviceName: json['deviceName'] as String? ?? 'Android Device',
      lastConnectedAt:
          DateTime.tryParse(json['lastConnectedAt'] as String? ?? '') ??
              DateTime.now(),
      wasHost: json['wasHost'] == true,
    );
  }

  Map<String, dynamic> toJson() => {
        'deviceId': deviceId,
        'deviceName': deviceName,
        'lastConnectedAt': lastConnectedAt.toIso8601String(),
        'wasHost': wasHost,
      };
}

class SavedDevice {
  final String deviceId;
  final String nickname;
  final String group;
  final bool isFavorite;
  final bool isTrusted;
  final bool isBlocked;
  final String platform;
  final bool isOnline;
  final DateTime addedAt;

  const SavedDevice({
    required this.deviceId,
    required this.nickname,
    this.group = 'Personal',
    this.isFavorite = false,
    this.isTrusted = false,
    this.isBlocked = false,
    this.platform = 'android',
    this.isOnline = false,
    required this.addedAt,
  });

  SavedDevice copyWith({
    String? nickname,
    String? group,
    bool? isFavorite,
    bool? isTrusted,
    bool? isBlocked,
    String? platform,
    bool? isOnline,
  }) {
    return SavedDevice(
      deviceId: deviceId,
      nickname: nickname ?? this.nickname,
      group: group ?? this.group,
      isFavorite: isFavorite ?? this.isFavorite,
      isTrusted: isTrusted ?? this.isTrusted,
      isBlocked: isBlocked ?? this.isBlocked,
      platform: platform ?? this.platform,
      isOnline: isOnline ?? this.isOnline,
      addedAt: addedAt,
    );
  }

  factory SavedDevice.fromJson(Map<String, dynamic> json) {
    return SavedDevice(
      deviceId: json['deviceId'] as String? ?? '',
      nickname: json['nickname'] as String? ?? 'Device',
      group: json['group'] as String? ?? 'Personal',
      isFavorite: json['isFavorite'] == true,
      isTrusted: json['isTrusted'] == true,
      isBlocked: json['isBlocked'] == true,
      platform: json['platform'] as String? ?? 'android',
      addedAt: DateTime.tryParse(json['addedAt'] as String? ?? '') ??
          DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() => {
        'deviceId': deviceId,
        'nickname': nickname,
        'group': group,
        'isFavorite': isFavorite,
        'isTrusted': isTrusted,
        'isBlocked': isBlocked,
        'platform': platform,
        'addedAt': addedAt.toIso8601String(),
      };
}

class SessionHistoryEntry {
  final String sessionId;
  final String peerId;
  final String peerName;
  final SessionRole role;
  final DateTime startedAt;
  final int durationSeconds;
  final bool wasRecorded;

  const SessionHistoryEntry({
    required this.sessionId,
    required this.peerId,
    required this.peerName,
    required this.role,
    required this.startedAt,
    required this.durationSeconds,
    this.wasRecorded = false,
  });

  factory SessionHistoryEntry.fromJson(Map<String, dynamic> json) {
    return SessionHistoryEntry(
      sessionId: json['sessionId'] as String? ?? '',
      peerId: json['peerId'] as String? ?? '',
      peerName: json['peerName'] as String? ?? 'Peer',
      role: json['role'] == 'host' ? SessionRole.host : SessionRole.controller,
      startedAt:
          DateTime.tryParse(json['startedAt'] as String? ?? '') ?? DateTime.now(),
      durationSeconds: (json['durationSeconds'] as int?) ?? 0,
      wasRecorded: json['wasRecorded'] == true,
    );
  }

  Map<String, dynamic> toJson() => {
        'sessionId': sessionId,
        'peerId': peerId,
        'peerName': peerName,
        'role': role == SessionRole.host ? 'host' : 'controller',
        'startedAt': startedAt.toIso8601String(),
        'durationSeconds': durationSeconds,
        'wasRecorded': wasRecorded,
      };
}

class ChatMessage {
  final String senderId;
  final String senderName;
  final String text;
  final DateTime timestamp;
  final bool isMine;

  const ChatMessage({
    required this.senderId,
    required this.senderName,
    required this.text,
    required this.timestamp,
    required this.isMine,
  });
}

enum TransferStatus { pending, transferring, paused, completed, failed, cancelled }

class FileTransferItem {
  final String transferId;
  final String fileName;
  final int fileSize;
  int bytesTransferred;
  final bool isUpload;
  TransferStatus status;
  double speedBytesPerSec;
  String? localPath;
  final DateTime timestamp;

  FileTransferItem({
    required this.transferId,
    required this.fileName,
    required this.fileSize,
    this.bytesTransferred = 0,
    required this.isUpload,
    this.status = TransferStatus.pending,
    this.speedBytesPerSec = 0,
    this.localPath,
    required this.timestamp,
  });

  double get progress =>
      fileSize > 0 ? (bytesTransferred / fileSize).clamp(0.0, 1.0) : 0.0;
}

class RecordingEntry {
  final String id;
  final String peerName;
  final String folderPath;
  final int frameCount;
  final int durationSeconds;
  final DateTime createdAt;

  const RecordingEntry({
    required this.id,
    required this.peerName,
    required this.folderPath,
    required this.frameCount,
    required this.durationSeconds,
    required this.createdAt,
  });

  factory RecordingEntry.fromJson(Map<String, dynamic> json) {
    return RecordingEntry(
      id: json['id'] as String? ?? '',
      peerName: json['peerName'] as String? ?? 'Peer',
      folderPath: json['folderPath'] as String? ?? '',
      frameCount: (json['frameCount'] as int?) ?? 0,
      durationSeconds: (json['durationSeconds'] as int?) ?? 0,
      createdAt:
          DateTime.tryParse(json['createdAt'] as String? ?? '') ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'peerName': peerName,
        'folderPath': folderPath,
        'frameCount': frameCount,
        'durationSeconds': durationSeconds,
        'createdAt': createdAt.toIso8601String(),
      };
}

class UserAccount {
  final String email;
  final String username;

  const UserAccount({required this.email, required this.username});

  factory UserAccount.fromJson(Map<String, dynamic> json) {
    return UserAccount(
      email: json['email'] as String? ?? '',
      username: json['username'] as String? ?? 'User',
    );
  }

  Map<String, dynamic> toJson() => {'email': email, 'username': username};
}

enum StreamQualityPreset {
  dataSaver('Data Saver', '480p • 10 FPS', 480, 48, 10),
  balanced('Balanced', '720p • 15 FPS', 720, 62, 15),
  high('Ultra Crisp', '1080p • 20 FPS', 1080, 74, 20),
  lowLatency('Low Latency', '640p • 24 FPS', 640, 50, 24);

  final String label;
  final String subtitle;
  final int maxWidth;
  final int jpegQuality;
  final int fps;

  const StreamQualityPreset(
    this.label,
    this.subtitle,
    this.maxWidth,
    this.jpegQuality,
    this.fps,
  );
}

enum InputControlMode { directTouch, touchpadMouse }

enum ScreenScaleMode { fitToScreen, originalResolution, adaptive }

class NativePermissionState {
  final bool accessibilityEnabled;
  final bool overlayEnabled;
  final bool notificationEnabled;
  final bool cameraEnabled;
  final bool micEnabled;
  final bool storageEnabled;
  final bool batteryIgnored;
  final bool isCapturing;

  const NativePermissionState({
    this.accessibilityEnabled = false,
    this.overlayEnabled = false,
    this.notificationEnabled = false,
    this.cameraEnabled = false,
    this.micEnabled = false,
    this.storageEnabled = false,
    this.batteryIgnored = false,
    this.isCapturing = false,
  });

  bool get allCoreReady => accessibilityEnabled && notificationEnabled;
}
