import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'models/session_models.dart';
import 'screens/activity_screen.dart';
import 'screens/devices_screen.dart';
import 'screens/home_screen.dart';
import 'screens/remote_viewer_screen.dart';
import 'screens/settings_screen.dart';
import 'services/native_bridge.dart';
import 'services/neuro_client.dart';
import 'theme/neuro_theme.dart';
import 'widgets/incoming_request_sheet.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: NeuroColors.bg,
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );
  runApp(const NeuroDeskApp());
}

class NeuroDeskApp extends StatefulWidget {
  const NeuroDeskApp({super.key});

  @override
  State<NeuroDeskApp> createState() => _NeuroDeskAppState();
}

class _NeuroDeskAppState extends State<NeuroDeskApp> with WidgetsBindingObserver {
  final NeuroClient _client = NeuroClient();
  final GlobalKey<NavigatorState> _navKey = GlobalKey<NavigatorState>();

  int _tabIndex = 0;
  String? _shownRequestId;
  String? _activeViewerSessionId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _client.addListener(_onClientChanged);
    _client.init();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _client.refreshPermissions();
    }
  }

  void _onClientChanged() {
    if (!mounted) return;
    setState(() {});

    final req = _client.pendingIncoming;
    if (req != null && _shownRequestId != req.sessionId) {
      _shownRequestId = req.sessionId;
      final ctx = _navKey.currentContext;
      if (ctx != null) {
        showDialog<void>(
          context: ctx,
          barrierDismissible: false,
          builder: (dialogCtx) => IncomingRequestDialog(
            request: req,
            accessibilityEnabled: _client.permissions.accessibilityEnabled,
            onDecline: () {
              Navigator.of(dialogCtx).pop();
              _client.declineIncomingRequest(req);
            },
            onAccept: (granted) {
              Navigator.of(dialogCtx).pop();
              _client.acceptIncomingRequest(req, granted);
            },
            onOpenAccessibility: () {
              NativeBridge.openAccessibilitySettings();
            },
          ),
        );
      }
    } else if (req == null) {
      _shownRequestId = null;
    }

    final session = _client.activeSession;
    if (session != null &&
        session.role == SessionRole.controller &&
        _activeViewerSessionId != session.sessionId) {
      _activeViewerSessionId = session.sessionId;
      _navKey.currentState?.push(
        MaterialPageRoute(
          builder: (_) => RemoteViewerScreen(client: _client),
        ),
      );
    } else if (session == null) {
      _activeViewerSessionId = null;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _client.removeListener(_onClientChanged);
    _client.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: _navKey,
      title: 'NeuroDesk',
      debugShowCheckedModeBanner: false,
      themeMode: _client.themeMode,
      theme: NeuroTheme.light(),
      darkTheme: NeuroTheme.dark(),
      home: Scaffold(
        body: IndexedStack(
          index: _tabIndex,
          children: [
            HomeScreen(client: _client),
            DevicesScreen(client: _client),
            ActivityScreen(client: _client),
            SettingsScreen(client: _client),
          ],
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _tabIndex,
          onDestinationSelected: (idx) => setState(() => _tabIndex = idx),
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.home_outlined),
              selectedIcon: Icon(Icons.home_rounded),
              label: 'Home',
            ),
            NavigationDestination(
              icon: Icon(Icons.devices_outlined),
              selectedIcon: Icon(Icons.devices_rounded),
              label: 'Devices',
            ),
            NavigationDestination(
              icon: Icon(Icons.folder_copy_outlined),
              selectedIcon: Icon(Icons.folder_copy_rounded),
              label: 'Activity',
            ),
            NavigationDestination(
              icon: Icon(Icons.settings_outlined),
              selectedIcon: Icon(Icons.settings_rounded),
              label: 'Settings',
            ),
          ],
        ),
      ),
    );
  }
}
