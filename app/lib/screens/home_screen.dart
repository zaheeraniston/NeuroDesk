import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/session_models.dart';
import '../services/neuro_client.dart';
import '../theme/neuro_theme.dart';
import 'permissions_screen.dart';
import 'qr_scanner_screen.dart';
import 'settings_screen.dart';

class HomeScreen extends StatefulWidget {
  final NeuroClient client;

  const HomeScreen({super.key, required this.client});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final TextEditingController _remoteIdController = TextEditingController();
  final TextEditingController _unattendedPassController = TextEditingController();
  bool _showPasswordField = false;

  @override
  void dispose() {
    _remoteIdController.dispose();
    _unattendedPassController.dispose();
    super.dispose();
  }

  void _copyMyId() {
    Clipboard.setData(ClipboardData(text: widget.client.deviceId));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Copied ID ${widget.client.formattedDeviceId}'),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  void _connectToPeer([String? presetId]) {
    final raw = presetId ?? _remoteIdController.text;
    FocusScope.of(context).unfocus();
    widget.client.requestConnection(
      targetId: raw,
      unattendedPassword: _showPasswordField ? _unattendedPassController.text : null,
    );
  }

  Future<void> _scanQr() async {
    final scanned = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => const QrScannerScreen()),
    );
    if (scanned != null && scanned.isNotEmpty) {
      await widget.client.connectFromQr(scanned);
    }
  }

  @override
  Widget build(BuildContext context) {
    final client = widget.client;
    final session = client.activeSession;
    final perms = client.permissions;

    return Scaffold(
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 14, 18, 28),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Top Bar
                    Row(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(11),
                          child: Image.asset(
                            'assets/images/neurodesk_icon.png',
                            width: 38,
                            height: 38,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'NeuroDesk',
                                style: TextStyle(
                                  fontSize: 19,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.4,
                                ),
                              ),
                              Text(
                                'Neurex Technology • ${client.networkType}',
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w500,
                                  color: NeuroColors.textMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        _RelayStatusPill(
                          status: client.relayStatus,
                          latencyMs: client.latencyMs,
                          onTap: () {
                            if (client.relayStatus == RelayStatus.disconnected) {
                              client.connectRelay();
                            } else {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => SettingsScreen(client: client),
                                ),
                              );
                            }
                          },
                        ),
                      ],
                    ),

                    const SizedBox(height: 18),

                    if (client.lastError != null) ...[
                      _InlineAlert(
                        message: client.lastError!,
                        color: NeuroColors.rose,
                        icon: Icons.error_outline_rounded,
                        onDismiss: client.clearMessages,
                      ),
                      const SizedBox(height: 14),
                    ] else if (client.statusMessage != null &&
                        !client.isConnectingOut) ...[
                      _InlineAlert(
                        message: client.statusMessage!,
                        color: NeuroColors.cyan,
                        icon: Icons.info_outline_rounded,
                        onDismiss: client.clearMessages,
                      ),
                      const SizedBox(height: 14),
                    ],

                    // Active Host Session Banner
                    if (session != null && session.role == SessionRole.host) ...[
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: NeuroColors.emerald.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: NeuroColors.emerald.withValues(alpha: 0.45),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 9,
                                  height: 9,
                                  decoration: const BoxDecoration(
                                    color: NeuroColors.emerald,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  'LIVE SESSION • ${client.sessionElapsedSeconds}s',
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.9,
                                    color: NeuroColors.emerald,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Text(
                              '${session.peerName} is connected to your device',
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 14),
                            SizedBox(
                              width: double.infinity,
                              child: ElevatedButton.icon(
                                onPressed: () => client.endActiveSession(),
                                icon: const Icon(Icons.stop_circle_outlined, size: 18),
                                label: const Text(
                                  'Disconnect Session',
                                  style: TextStyle(fontWeight: FontWeight.w700),
                                ),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: NeuroColors.rose,
                                  foregroundColor: Colors.white,
                                  elevation: 0,
                                  padding: const EdgeInsets.symmetric(vertical: 12),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],

                    // This Device Card
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(18),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Text(
                                  'THIS DEVICE ADDRESS',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 1.0,
                                    color: NeuroColors.textMuted,
                                  ),
                                ),
                                const Spacer(),
                                Text(
                                  client.deviceName,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: NeuroColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Expanded(
                                  child: SelectableText(
                                    client.formattedDeviceId.isEmpty
                                        ? '--- --- ---'
                                        : client.formattedDeviceId,
                                    style: NeuroTheme.mono(
                                      fontSize: 26,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 1.4,
                                    ),
                                  ),
                                ),
                                IconButton(
                                  onPressed: () => showMyQrSheet(context, client),
                                  icon: const Icon(
                                    Icons.qr_code_2_rounded,
                                    color: NeuroColors.indigo,
                                  ),
                                  tooltip: 'Show QR Code',
                                ),
                                IconButton(
                                  onPressed: _copyMyId,
                                  icon: const Icon(
                                    Icons.copy_rounded,
                                    color: NeuroColors.cyan,
                                  ),
                                  tooltip: 'Copy Device ID',
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            const Divider(),
                            const SizedBox(height: 10),
                            InkWell(
                              onTap: () async {
                                await Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => PermissionsScreen(client: client),
                                  ),
                                );
                                client.refreshPermissions();
                              },
                              borderRadius: BorderRadius.circular(10),
                              child: Row(
                                children: [
                                  Icon(
                                    perms.allCoreReady
                                        ? Icons.verified_user_rounded
                                        : Icons.gpp_maybe_rounded,
                                    size: 18,
                                    color: perms.allCoreReady
                                        ? NeuroColors.emerald
                                        : NeuroColors.amber,
                                  ),
                                  const SizedBox(width: 9),
                                  Expanded(
                                    child: Text(
                                      perms.allCoreReady
                                          ? 'Full remote control permissions ready'
                                          : 'Enable Accessibility & Notifications for full control',
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w600,
                                        color: perms.allCoreReady
                                            ? NeuroColors.textSecondary
                                            : NeuroColors.amber,
                                      ),
                                    ),
                                  ),
                                  const Icon(
                                    Icons.chevron_right_rounded,
                                    color: NeuroColors.textMuted,
                                    size: 20,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                    const SizedBox(height: 16),

                    // Connect to Remote Device Card
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(18),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Expanded(
                                  child: Text(
                                    'CONNECT TO REMOTE DEVICE',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 1.0,
                                      color: NeuroColors.textMuted,
                                    ),
                                  ),
                                ),
                                TextButton.icon(
                                  onPressed: _scanQr,
                                  icon: const Icon(Icons.qr_code_scanner_rounded, size: 17),
                                  label: const Text('Scan QR'),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            TextField(
                              controller: _remoteIdController,
                              keyboardType: TextInputType.number,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                                LengthLimitingTextInputFormatter(9),
                                _NineDigitFormatter(),
                              ],
                              style: NeuroTheme.mono(
                                fontSize: 20,
                                fontWeight: FontWeight.w600,
                                letterSpacing: 1.4,
                              ),
                              decoration: const InputDecoration(
                                hintText: '000 000 000',
                                prefixIcon: Icon(
                                  Icons.phonelink_setup_rounded,
                                  color: NeuroColors.textMuted,
                                ),
                              ),
                              onSubmitted: (_) => _connectToPeer(),
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                TextButton.icon(
                                  onPressed: () => setState(
                                    () => _showPasswordField = !_showPasswordField,
                                  ),
                                  icon: Icon(
                                    _showPasswordField
                                        ? Icons.lock_open_rounded
                                        : Icons.lock_outline_rounded,
                                    size: 16,
                                  ),
                                  label: Text(
                                    _showPasswordField
                                        ? 'Hide Unattended Password'
                                        : 'Use Unattended Password',
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                ),
                              ],
                            ),
                            if (_showPasswordField) ...[
                              TextField(
                                controller: _unattendedPassController,
                                obscureText: true,
                                decoration: const InputDecoration(
                                  hintText: 'Unattended access password',
                                  prefixIcon: Icon(Icons.password_rounded),
                                ),
                              ),
                              const SizedBox(height: 12),
                            ],
                            if (client.isConnectingOut)
                              Row(
                                children: [
                                  Expanded(
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 14,
                                        vertical: 13,
                                      ),
                                      decoration: BoxDecoration(
                                        color: NeuroColors.bg,
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(color: NeuroColors.border),
                                      ),
                                      child: Row(
                                        children: [
                                          const SizedBox(
                                            width: 16,
                                            height: 16,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              color: NeuroColors.cyan,
                                            ),
                                          ),
                                          const SizedBox(width: 12),
                                          Expanded(
                                            child: Text(
                                              client.statusMessage ??
                                                  'Awaiting approval...',
                                              style: const TextStyle(
                                                fontSize: 13,
                                                color: NeuroColors.textSecondary,
                                              ),
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  OutlinedButton(
                                    onPressed: client.cancelOutgoingRequest,
                                    child: const Text('Cancel'),
                                  ),
                                ],
                              )
                            else
                              SizedBox(
                                width: double.infinity,
                                child: ElevatedButton.icon(
                                  onPressed:
                                      session == null ? () => _connectToPeer() : null,
                                  icon: const Icon(Icons.bolt_rounded, size: 20),
                                  label: const Text(
                                    'Connect',
                                    style: TextStyle(
                                      fontSize: 14.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: NeuroColors.cyan,
                                    foregroundColor: const Color(0xFF04121A),
                                    disabledBackgroundColor: NeuroColors.border,
                                    elevation: 0,
                                    padding: const EdgeInsets.symmetric(vertical: 15),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),

                    const SizedBox(height: 22),

                    // Recent Connections
                    const Text(
                      'RECENT CONNECTIONS',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.1,
                        color: NeuroColors.textMuted,
                      ),
                    ),
                    const SizedBox(height: 10),
                    if (client.recentDevices.isEmpty)
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 18,
                            vertical: 22,
                          ),
                          child: Center(
                            child: Column(
                              children: [
                                const Icon(
                                  Icons.devices_other_rounded,
                                  color: NeuroColors.textMuted,
                                  size: 28,
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  'No recent sessions yet',
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w600,
                                    color: NeuroColors.textSecondary.withValues(alpha: 0.9),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      )
                    else
                      ...client.recentDevices.map(
                        (device) => Card(
                          margin: const EdgeInsets.only(bottom: 10),
                          child: ListTile(
                            leading: const Icon(
                              Icons.smartphone_rounded,
                              color: NeuroColors.indigo,
                            ),
                            title: Text(
                              device.deviceName,
                              style: const TextStyle(fontWeight: FontWeight.w600),
                            ),
                            subtitle: Text(
                              NeuroClient.formatId(device.deviceId),
                              style: NeuroTheme.mono(
                                fontSize: 12,
                                color: NeuroColors.textMuted,
                              ),
                            ),
                            trailing: const Icon(
                              Icons.arrow_forward_rounded,
                              color: NeuroColors.cyan,
                            ),
                            onTap: session == null
                                ? () => _connectToPeer(device.deviceId)
                                : null,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RelayStatusPill extends StatelessWidget {
  final RelayStatus status;
  final int latencyMs;
  final VoidCallback onTap;

  const _RelayStatusPill({
    required this.status,
    required this.latencyMs,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final (label, color) = switch (status) {
      RelayStatus.online => (
          latencyMs > 0 ? '${latencyMs}ms' : 'Online',
          NeuroColors.emerald
        ),
      RelayStatus.connecting => ('Connecting', NeuroColors.amber),
      RelayStatus.disconnected => ('Offline', NeuroColors.rose),
    };

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: color.withValues(alpha: 0.35)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _InlineAlert extends StatelessWidget {
  final String message;
  final Color color;
  final IconData icon;
  final VoidCallback onDismiss;

  const _InlineAlert({
    required this.message,
    required this.color,
    required this.icon,
    required this.onDismiss,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: TextStyle(fontSize: 12.5, color: color, height: 1.3),
            ),
          ),
          InkWell(
            onTap: onDismiss,
            child: Icon(Icons.close_rounded, color: color, size: 18),
          ),
        ],
      ),
    );
  }
}

class _NineDigitFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final digits = newValue.text.replaceAll(RegExp(r'[^0-9]'), '');
    final buf = StringBuffer();
    for (int i = 0; i < digits.length && i < 9; i++) {
      if (i == 3 || i == 6) buf.write(' ');
      buf.write(digits[i]);
    }
    final formatted = buf.toString();
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}
