import 'package:flutter/material.dart';
import '../models/session_models.dart';
import '../services/neuro_client.dart';
import '../theme/neuro_theme.dart';

class SettingsScreen extends StatefulWidget {
  final NeuroClient client;

  const SettingsScreen({super.key, required this.client});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late TextEditingController _nameCtrl;
  late TextEditingController _serverCtrl;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.client.deviceName);
    _serverCtrl = TextEditingController(text: widget.client.serverUrl);
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _serverCtrl.dispose();
    super.dispose();
  }

  Future<void> _showAuthDialog() async {
    final emailCtrl = TextEditingController();
    final userCtrl = TextEditingController();
    final passCtrl = TextEditingController();
    String mode = 'login';

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          backgroundColor: NeuroColors.surface,
          title: Text(
            mode == 'login'
                ? 'Sign In'
                : mode == 'signup'
                    ? 'Create Account'
                    : 'Reset Password',
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: emailCtrl,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(labelText: 'Email'),
                ),
                if (mode == 'signup') ...[
                  const SizedBox(height: 10),
                  TextField(
                    controller: userCtrl,
                    decoration: const InputDecoration(labelText: 'Username'),
                  ),
                ],
                const SizedBox(height: 10),
                TextField(
                  controller: passCtrl,
                  obscureText: true,
                  decoration: InputDecoration(
                    labelText: mode == 'reset' ? 'New Password' : 'Password',
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  children: [
                    TextButton(
                      onPressed: () => setLocal(() => mode = 'login'),
                      child: const Text('Login'),
                    ),
                    TextButton(
                      onPressed: () => setLocal(() => mode = 'signup'),
                      child: const Text('Sign Up'),
                    ),
                    TextButton(
                      onPressed: () => setLocal(() => mode = 'reset'),
                      child: const Text('Forgot?'),
                    ),
                  ],
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
            ElevatedButton(
              onPressed: () {
                if (mode == 'signup') {
                  widget.client.signUp(emailCtrl.text, userCtrl.text, passCtrl.text);
                } else if (mode == 'reset') {
                  widget.client.resetPassword(emailCtrl.text, passCtrl.text);
                } else {
                  widget.client.login(emailCtrl.text, passCtrl.text);
                }
                Navigator.pop(ctx);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: NeuroColors.cyan,
                foregroundColor: const Color(0xFF04121A),
              ),
              child: const Text('Submit'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showPasswordSetDialog({required bool isPin}) async {
    final ctrl = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: NeuroColors.surface,
        title: Text(isPin ? 'Set 2FA Security PIN' : 'Set Unattended Password'),
        content: TextField(
          controller: ctrl,
          obscureText: true,
          keyboardType: isPin ? TextInputType.number : TextInputType.text,
          decoration: InputDecoration(
            hintText: isPin ? '4-6 digit PIN (empty to disable)' : 'Password (empty to disable)',
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () {
              if (isPin) {
                widget.client.setTwoFactorPin(ctrl.text.trim());
              } else {
                widget.client.setUnattendedPassword(ctrl.text.trim());
              }
              Navigator.pop(ctx);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.client;

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 32),
        children: [
          // Account
          const _SectionHeader('USER ACCOUNT & SYNC'),
          Card(
            child: ListTile(
              leading: const CircleAvatar(
                backgroundColor: NeuroColors.surfaceElevated,
                child: Icon(Icons.person_outline_rounded, color: NeuroColors.cyan),
              ),
              title: Text(
                c.userAccount?.username ?? 'Guest Mode',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: Text(
                c.userAccount?.email ?? 'Sign in to sync saved devices',
                style: const TextStyle(fontSize: 12, color: NeuroColors.textMuted),
              ),
              trailing: c.userAccount == null
                  ? ElevatedButton(
                      onPressed: _showAuthDialog,
                      child: const Text('Sign In'),
                    )
                  : TextButton(
                      onPressed: c.logout,
                      child: const Text('Logout', style: TextStyle(color: NeuroColors.rose)),
                    ),
            ),
          ),

          const SizedBox(height: 20),
          const _SectionHeader('APPEARANCE & LANGUAGE'),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Theme', style: TextStyle(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 8),
                  SegmentedButton<ThemeMode>(
                    segments: const [
                      ButtonSegment(value: ThemeMode.dark, label: Text('Dark')),
                      ButtonSegment(value: ThemeMode.light, label: Text('Light')),
                      ButtonSegment(value: ThemeMode.system, label: Text('System')),
                    ],
                    selected: {c.themeMode},
                    onSelectionChanged: (s) => c.setThemeMode(s.first),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Language', style: TextStyle(fontWeight: FontWeight.w600)),
                      DropdownButton<String>(
                        value: c.language,
                        items: const [
                          DropdownMenuItem(value: 'en', child: Text('English')),
                          DropdownMenuItem(value: 'hi', child: Text('हिन्दी (Hindi)')),
                        ],
                        onChanged: (v) {
                          if (v != null) c.setLanguage(v);
                        },
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 20),
          const _SectionHeader('GLOBAL RELAY & NETWORK'),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: _nameCtrl,
                    decoration: const InputDecoration(labelText: 'Device Alias'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _serverCtrl,
                    style: NeuroTheme.mono(fontSize: 12.5),
                    decoration: const InputDecoration(
                      labelText: 'Relay WebSocket Endpoint (wss:// for Global)',
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    children: [
                      ActionChip(
                        label: const Text('Emulator 10.0.2.2'),
                        onPressed: () => _serverCtrl.text = 'ws://10.0.2.2:8765',
                      ),
                      ActionChip(
                        label: const Text('LAN Default'),
                        onPressed: () => _serverCtrl.text = 'ws://192.168.1.100:8765',
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Network: ${c.networkType} • ${c.networkQualityLabel} (${c.latencyMs}ms)',
                          style: const TextStyle(fontSize: 12, color: NeuroColors.textSecondary),
                        ),
                      ),
                      ElevatedButton(
                        onPressed: () {
                          c.updateDeviceName(_nameCtrl.text);
                          c.updateServerUrl(_serverCtrl.text);
                          FocusScope.of(context).unfocus();
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: NeuroColors.cyan,
                          foregroundColor: const Color(0xFF04121A),
                        ),
                        child: const Text('Apply'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 20),
          const _SectionHeader('SECURITY & PRIVACY'),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.password_rounded, color: NeuroColors.cyan),
                  title: const Text('Unattended Access Password'),
                  subtitle: Text(c.hasUnattendedPassword ? 'Enabled' : 'Disabled'),
                  onTap: () => _showPasswordSetDialog(isPin: false),
                ),
                const Divider(),
                ListTile(
                  leading: const Icon(Icons.pin_outlined, color: NeuroColors.indigo),
                  title: const Text('Two-Factor PIN'),
                  subtitle: Text(c.hasTwoFactorPin ? 'Enabled' : 'Disabled'),
                  onTap: () => _showPasswordSetDialog(isPin: true),
                ),
                const Divider(),
                SwitchListTile(
                  title: const Text('Block Incoming Connections'),
                  value: c.blockIncoming,
                  onChanged: c.setBlockIncoming,
                ),
                SwitchListTile(
                  title: const Text('Screen Privacy Mode'),
                  value: c.privacyMode,
                  onChanged: c.setPrivacyMode,
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),
          const _SectionHeader('DISPLAY, INPUT & DATA USAGE'),
          Card(
            child: Column(
              children: [
                RadioGroup<StreamQualityPreset>(
                  groupValue: c.qualityPreset,
                  onChanged: (val) {
                    if (val != null) c.updateQualityPreset(val);
                  },
                  child: Column(
                    children: StreamQualityPreset.values.map((preset) {
                      return RadioListTile<StreamQualityPreset>(
                        value: preset,
                        activeColor: NeuroColors.cyan,
                        title: Text(preset.label),
                        subtitle: Text(preset.subtitle,
                            style: const TextStyle(fontSize: 12, color: NeuroColors.textMuted)),
                      );
                    }).toList(),
                  ),
                ),
                const Divider(),
                SwitchListTile(
                  title: const Text('Automatic Quality Adjustment'),
                  value: c.adaptiveQuality,
                  onChanged: c.setAdaptiveQuality,
                ),
                SwitchListTile(
                  title: const Text('Two-Way Clipboard Sync'),
                  value: c.clipboardEnabled,
                  onChanged: c.setClipboardEnabled,
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: Row(
                    children: [
                      const Text('Mouse Sensitivity'),
                      Expanded(
                        child: Slider(
                          value: c.mouseSensitivity,
                          min: 0.5,
                          max: 2.5,
                          onChanged: c.setMouseSensitivity,
                        ),
                      ),
                    ],
                  ),
                ),
                ListTile(
                  title: const Text('Data Usage (Session/Relay)'),
                  subtitle: Text(
                    'Sent: ${(c.bytesSent / 1024).toStringAsFixed(1)} KB • Received: ${(c.bytesReceived / 1024).toStringAsFixed(1)} KB',
                    style: const TextStyle(fontSize: 12, color: NeuroColors.textMuted),
                  ),
                  trailing: TextButton(
                    onPressed: c.clearCache,
                    child: const Text('Clear Cache'),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),
          const _SectionHeader('ABOUT NEURODESK'),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Image.asset('assets/images/neurodesk_icon.png',
                            width: 46, height: 46),
                      ),
                      const SizedBox(width: 14),
                      const Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('NeuroDesk',
                              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                          Text('Version 1.0.0 • Android Edition',
                              style: TextStyle(fontSize: 12, color: NeuroColors.textSecondary)),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  const Divider(),
                  const SizedBox(height: 12),
                  const _AboutRow(label: 'Organization', value: 'Neurex Technology'),
                  const SizedBox(height: 6),
                  const _AboutRow(label: 'Lead Developer', value: 'Zaheer Abbas'),
                  const SizedBox(height: 6),
                  const _AboutRow(label: 'Security Model', value: 'Explicit Per-Session Consent'),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String text;
  const _SectionHeader(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          letterSpacing: 1.1,
          color: NeuroColors.textMuted,
        ),
      ),
    );
  }
}

class _AboutRow extends StatelessWidget {
  final String label;
  final String value;
  const _AboutRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: const TextStyle(fontSize: 13, color: NeuroColors.textMuted)),
        Text(value, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
      ],
    );
  }
}
