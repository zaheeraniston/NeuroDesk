import 'package:flutter/material.dart';
import '../models/session_models.dart';
import '../theme/neuro_theme.dart';

class IncomingRequestDialog extends StatefulWidget {
  final IncomingRequest request;
  final bool accessibilityEnabled;
  final VoidCallback onDecline;
  final void Function(PermissionProfile granted) onAccept;
  final VoidCallback onOpenAccessibility;

  const IncomingRequestDialog({
    super.key,
    required this.request,
    required this.accessibilityEnabled,
    required this.onDecline,
    required this.onAccept,
    required this.onOpenAccessibility,
  });

  @override
  State<IncomingRequestDialog> createState() => _IncomingRequestDialogState();
}

class _IncomingRequestDialogState extends State<IncomingRequestDialog> {
  late bool _viewScreen;
  late bool _remoteControl;
  late bool _navigationKeys;
  late bool _clipboard;

  @override
  void initState() {
    super.initState();
    _viewScreen = widget.request.requestedPermissions.viewScreen;
    _remoteControl = widget.request.requestedPermissions.remoteControl &&
        widget.accessibilityEnabled;
    _navigationKeys = widget.request.requestedPermissions.navigationKeys &&
        widget.accessibilityEnabled;
    _clipboard = widget.request.requestedPermissions.clipboard;
  }

  @override
  Widget build(BuildContext context) {
    final formattedId = _formatId(widget.request.requesterId);

    return Dialog(
      backgroundColor: NeuroColors.surface,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: NeuroColors.borderHighlight, width: 1),
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: NeuroColors.cyan.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: NeuroColors.cyan.withValues(alpha: 0.3),
                    ),
                  ),
                  child: const Icon(
                    Icons.verified_user_outlined,
                    color: NeuroColors.cyan,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Incoming Connection',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: NeuroColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Explicit permission required',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: NeuroColors.textSecondary.withValues(alpha: 0.9),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: NeuroColors.bg,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: NeuroColors.border),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.smartphone_rounded,
                    color: NeuroColors.indigo,
                    size: 20,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.request.requesterName,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: NeuroColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'ID: $formattedId',
                          style: NeuroTheme.mono(
                            fontSize: 12.5,
                            color: NeuroColors.cyan,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            const Text(
              'SESSION PERMISSIONS',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.0,
                color: NeuroColors.textMuted,
              ),
            ),
            const SizedBox(height: 10),
            _PermissionToggle(
              icon: Icons.visibility_outlined,
              title: 'View Live Screen',
              subtitle: 'Stream your display to this peer',
              value: _viewScreen,
              onChanged: (v) => setState(() => _viewScreen = v),
            ),
            _PermissionToggle(
              icon: Icons.touch_app_outlined,
              title: 'Touch & Gesture Control',
              subtitle: widget.accessibilityEnabled
                  ? 'Allow remote taps, swipes & typing'
                  : 'Requires Accessibility Service enabled',
              value: _remoteControl,
              enabled: widget.accessibilityEnabled,
              onChanged: (v) => setState(() => _remoteControl = v),
            ),
            _PermissionToggle(
              icon: Icons.apps_outlined,
              title: 'System Navigation Keys',
              subtitle: widget.accessibilityEnabled
                  ? 'Back, Home, Recents & Notifications'
                  : 'Requires Accessibility Service enabled',
              value: _navigationKeys,
              enabled: widget.accessibilityEnabled,
              onChanged: (v) => setState(() => _navigationKeys = v),
            ),
            _PermissionToggle(
              icon: Icons.content_paste_outlined,
              title: 'Clipboard Sync',
              subtitle: 'Share copied text between devices',
              value: _clipboard,
              onChanged: (v) => setState(() => _clipboard = v),
            ),
            if (!widget.accessibilityEnabled) ...[
              const SizedBox(height: 10),
              InkWell(
                onTap: widget.onOpenAccessibility,
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: NeuroColors.amber.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: NeuroColors.amber.withValues(alpha: 0.35),
                    ),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.info_outline, color: NeuroColors.amber, size: 18),
                      SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Accessibility is off. Peer can view screen only unless you enable it in Settings.',
                          style: TextStyle(
                            fontSize: 12,
                            color: NeuroColors.amber,
                            height: 1.3,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: widget.onDecline,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: NeuroColors.textPrimary,
                      side: const BorderSide(color: NeuroColors.borderHighlight),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text(
                      'Decline',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: ElevatedButton(
                    onPressed: _viewScreen
                        ? () {
                            widget.onAccept(
                              PermissionProfile(
                                viewScreen: _viewScreen,
                                remoteControl: _remoteControl,
                                navigationKeys: _navigationKeys,
                                clipboard: _clipboard,
                              ),
                            );
                          }
                        : null,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: NeuroColors.cyan,
                      foregroundColor: const Color(0xFF04121A),
                      disabledBackgroundColor: NeuroColors.border,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text(
                      'Allow & Share',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String _formatId(String raw) {
    final clean = raw.replaceAll(RegExp(r'\s+'), '');
    if (clean.length != 9) return clean;
    return '${clean.substring(0, 3)} ${clean.substring(3, 6)} ${clean.substring(6, 9)}';
  }
}

class _PermissionToggle extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final bool enabled;
  final ValueChanged<bool> onChanged;

  const _PermissionToggle({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Icon(
            icon,
            size: 19,
            color: enabled ? NeuroColors.textSecondary : NeuroColors.textMuted,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: enabled
                        ? NeuroColors.textPrimary
                        : NeuroColors.textMuted,
                  ),
                ),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: NeuroColors.textMuted,
                  ),
                ),
              ],
            ),
          ),
          Switch.adaptive(
            value: value,
            activeTrackColor: NeuroColors.cyan.withValues(alpha: 0.4),
            activeThumbColor: NeuroColors.cyan,
            onChanged: enabled ? onChanged : null,
          ),
        ],
      ),
    );
  }
}
