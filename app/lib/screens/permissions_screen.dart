import 'package:flutter/material.dart';
import '../services/native_bridge.dart';
import '../services/neuro_client.dart';
import '../theme/neuro_theme.dart';

class PermissionsScreen extends StatelessWidget {
  final NeuroClient client;

  const PermissionsScreen({super.key, required this.client});

  @override
  Widget build(BuildContext context) {
    final perms = client.permissions;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Permissions & Services'),
        actions: [
          IconButton(
            onPressed: client.refreshPermissions,
            icon: const Icon(Icons.refresh_rounded, color: NeuroColors.textSecondary),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
        children: [
          _PermissionCard(
            icon: Icons.touch_app_rounded,
            title: 'Accessibility Service (Remote Control)',
            badge: perms.accessibilityEnabled ? 'Enabled' : 'Required',
            badgeColor:
                perms.accessibilityEnabled ? NeuroColors.emerald : NeuroColors.amber,
            description:
                'Allows NeuroDesk to perform remote taps, swipes, text input, and Back/Home navigation.',
            actionLabel: perms.accessibilityEnabled ? 'Manage' : 'Enable',
            onAction: NativeBridge.openAccessibilitySettings,
          ),
          const SizedBox(height: 12),
          _PermissionCard(
            icon: Icons.notifications_active_outlined,
            title: 'Notification Permission',
            badge: perms.notificationEnabled ? 'Granted' : 'Required',
            badgeColor:
                perms.notificationEnabled ? NeuroColors.emerald : NeuroColors.amber,
            description:
                'Shows active session foreground notification with an instant Disconnect button.',
            actionLabel: perms.notificationEnabled ? 'Granted' : 'Allow',
            isActionDisabled: perms.notificationEnabled,
            onAction: () async {
              await NativeBridge.requestPermission('notification');
              await client.refreshPermissions();
            },
          ),
          const SizedBox(height: 12),
          _PermissionCard(
            icon: Icons.camera_alt_outlined,
            title: 'Camera (QR Code Scanner)',
            badge: perms.cameraEnabled ? 'Granted' : 'Optional',
            badgeColor:
                perms.cameraEnabled ? NeuroColors.emerald : NeuroColors.textMuted,
            description: 'Used to scan another device’s NeuroDesk QR code.',
            actionLabel: perms.cameraEnabled ? 'Granted' : 'Allow',
            isActionDisabled: perms.cameraEnabled,
            onAction: () async {
              await NativeBridge.requestPermission('camera');
              await client.refreshPermissions();
            },
          ),
          const SizedBox(height: 12),
          _PermissionCard(
            icon: Icons.mic_none_rounded,
            title: 'Microphone (Audio Sharing)',
            badge: perms.micEnabled ? 'Granted' : 'Optional',
            badgeColor: perms.micEnabled ? NeuroColors.emerald : NeuroColors.textMuted,
            description: 'Required only if you enable two-way voice during a session.',
            actionLabel: perms.micEnabled ? 'Granted' : 'Allow',
            isActionDisabled: perms.micEnabled,
            onAction: () async {
              await NativeBridge.requestPermission('mic');
              await client.refreshPermissions();
            },
          ),
          const SizedBox(height: 12),
          _PermissionCard(
            icon: Icons.folder_outlined,
            title: 'Storage & Media Permission',
            badge: perms.storageEnabled ? 'Granted' : 'Optional',
            badgeColor:
                perms.storageEnabled ? NeuroColors.emerald : NeuroColors.textMuted,
            description: 'Allows saving screenshots, recordings, and file transfers.',
            actionLabel: perms.storageEnabled ? 'Granted' : 'Allow',
            isActionDisabled: perms.storageEnabled,
            onAction: () async {
              await NativeBridge.requestPermission('storage');
              await client.refreshPermissions();
            },
          ),
          const SizedBox(height: 12),
          _PermissionCard(
            icon: Icons.layers_outlined,
            title: 'Display Over Other Apps',
            badge: perms.overlayEnabled ? 'Granted' : 'Optional',
            badgeColor:
                perms.overlayEnabled ? NeuroColors.emerald : NeuroColors.textMuted,
            description: 'Allows floating indicators during active remote sessions.',
            actionLabel: perms.overlayEnabled ? 'Manage' : 'Allow',
            onAction: NativeBridge.openOverlaySettings,
          ),
          const SizedBox(height: 12),
          _PermissionCard(
            icon: Icons.battery_saver_rounded,
            title: 'Battery Optimization Exemption',
            badge: perms.batteryIgnored ? 'Unrestricted' : 'Recommended',
            badgeColor:
                perms.batteryIgnored ? NeuroColors.emerald : NeuroColors.amber,
            description:
                'Prevents Android from killing background connections during long sessions.',
            actionLabel: perms.batteryIgnored ? 'Optimized' : 'Allow',
            isActionDisabled: perms.batteryIgnored,
            onAction: NativeBridge.openBatteryOptimizationSettings,
          ),
        ],
      ),
    );
  }
}

class _PermissionCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String badge;
  final Color badgeColor;
  final String description;
  final String actionLabel;
  final bool isActionDisabled;
  final VoidCallback? onAction;

  const _PermissionCard({
    required this.icon,
    required this.title,
    required this.badge,
    required this.badgeColor,
    required this.description,
    required this.actionLabel,
    this.isActionDisabled = false,
    required this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 20, color: NeuroColors.cyan),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: badgeColor.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    badge,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: badgeColor,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              description,
              style: const TextStyle(
                fontSize: 12.5,
                color: NeuroColors.textSecondary,
                height: 1.35,
              ),
            ),
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerRight,
              child: OutlinedButton(
                onPressed: isActionDisabled ? null : onAction,
                child: Text(actionLabel),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
