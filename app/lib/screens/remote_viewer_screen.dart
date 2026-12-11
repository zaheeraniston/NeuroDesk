import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/session_models.dart';
import '../services/native_bridge.dart';
import '../services/neuro_client.dart';
import '../theme/neuro_theme.dart';

class RemoteViewerScreen extends StatefulWidget {
  final NeuroClient client;

  const RemoteViewerScreen({super.key, required this.client});

  @override
  State<RemoteViewerScreen> createState() => _RemoteViewerScreenState();
}

class _RemoteViewerScreenState extends State<RemoteViewerScreen> {
  final TransformationController _zoomController = TransformationController();
  bool _dockExpanded = true;
  bool _fullscreen = false;
  bool _isLandscape = false;
  ScreenScaleMode _scaleMode = ScreenScaleMode.fitToScreen;

  // Virtual Mouse Cursor (0..1 normalized)
  Offset _cursorPos = const Offset(0.5, 0.5);
  Offset? _panStartLocal;
  Offset? _lastPanLocal;
  DateTime? _panStartTime;
  Offset? _lastTapIndicator;

  @override
  void initState() {
    super.initState();
    widget.client.addListener(_onClientUpdate);
  }

  @override
  void dispose() {
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    _zoomController.dispose();
    widget.client.removeListener(_onClientUpdate);
    super.dispose();
  }

  void _onClientUpdate() {
    if (!mounted) return;
    if (widget.client.activeSession == null) {
      Navigator.of(context).maybePop();
    } else {
      setState(() {});
    }
  }

  void _toggleFullscreen() {
    setState(() => _fullscreen = !_fullscreen);
    SystemChrome.setEnabledSystemUIMode(
      _fullscreen ? SystemUiMode.immersiveSticky : SystemUiMode.edgeToEdge,
    );
  }

  void _toggleOrientation() {
    setState(() => _isLandscape = !_isLandscape);
    SystemChrome.setPreferredOrientations(
      _isLandscape
          ? [DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]
          : [DeviceOrientation.portraitUp],
    );
  }

  void _showTapFeedback(Offset localPos) {
    setState(() => _lastTapIndicator = localPos);
    Future.delayed(const Duration(milliseconds: 280), () {
      if (mounted) setState(() => _lastTapIndicator = null);
    });
  }

  String _formatDuration(int totalSeconds) {
    final m = (totalSeconds ~/ 60).toString().padLeft(2, '0');
    final s = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  Future<void> _openKeyboardSheet() async {
    final ctrl = TextEditingController();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: NeuroColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(
          left: 18,
          right: 18,
          top: 18,
          bottom: MediaQuery.of(ctx).viewInsets.bottom + 18,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Virtual Keyboard & Shortcuts',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: ctrl,
                    autofocus: true,
                    decoration: const InputDecoration(
                      hintText: 'Type text to send to remote field...',
                    ),
                    onSubmitted: (val) {
                      if (val.isNotEmpty) widget.client.sendTextInput(val);
                      Navigator.pop(ctx);
                    },
                  ),
                ),
                const SizedBox(width: 8),
                ElevatedButton(
                  onPressed: () {
                    if (ctrl.text.isNotEmpty) {
                      widget.client.sendTextInput(ctrl.text);
                    }
                    Navigator.pop(ctx);
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: NeuroColors.cyan,
                    foregroundColor: const Color(0xFF04121A),
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
                  ),
                  child: const Text('Send'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            const Text(
              'QUICK KEYS & PC SHORTCUTS',
              style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: NeuroColors.textMuted),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final k in [
                  'Ctrl+C',
                  'Ctrl+V',
                  'Ctrl+Alt+Del',
                  'Alt+Tab',
                  'Win',
                  'Esc',
                  'F1',
                  'F5',
                  'F11',
                  'F12',
                ])
                  ActionChip(
                    label: Text(k, style: NeuroTheme.mono(fontSize: 11.5)),
                    onPressed: () {
                      widget.client.sendTextInput('[$k]');
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('Sent $k'),
                          duration: const Duration(milliseconds: 800),
                        ),
                      );
                    },
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openChatSheet() async {
    final ctrl = TextEditingController();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: NeuroColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => Padding(
          padding: EdgeInsets.only(
            left: 18,
            right: 18,
            top: 18,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 18,
          ),
          child: SizedBox(
            height: 360,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'In-Session Chat',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 10),
                Expanded(
                  child: widget.client.chatMessages.isEmpty
                      ? const Center(
                          child: Text('No messages yet',
                              style: TextStyle(color: NeuroColors.textMuted)),
                        )
                      : ListView.builder(
                          itemCount: widget.client.chatMessages.length,
                          itemBuilder: (_, i) {
                            final m = widget.client.chatMessages[i];
                            return Align(
                              alignment: m.isMine
                                  ? Alignment.centerRight
                                  : Alignment.centerLeft,
                              child: Container(
                                margin: const EdgeInsets.only(bottom: 8),
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 8),
                                decoration: BoxDecoration(
                                  color: m.isMine
                                      ? NeuroColors.cyan.withValues(alpha: 0.18)
                                      : NeuroColors.surfaceElevated,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(m.text),
                              ),
                            );
                          },
                        ),
                ),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: ctrl,
                        decoration: const InputDecoration(hintText: 'Message...'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                      icon: const Icon(Icons.send_rounded, color: NeuroColors.cyan),
                      onPressed: () {
                        if (ctrl.text.trim().isNotEmpty) {
                          widget.client.sendChatMessage(ctrl.text);
                          ctrl.clear();
                          setLocal(() {});
                        }
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _openFilesSheet() async {
    widget.client.requestRemoteFiles();
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: NeuroColors.surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SizedBox(
        height: 440,
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'File Transfer & Remote Files',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                    ),
                  ),
                  ElevatedButton.icon(
                    onPressed: () async {
                      final paths = await NativeBridge.pickFiles();
                      for (final p in paths) {
                        widget.client.sendFile(File(p));
                      }
                    },
                    icon: const Icon(Icons.upload_file_rounded, size: 17),
                    label: const Text('Send Files'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: NeuroColors.cyan,
                      foregroundColor: const Color(0xFF04121A),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Expanded(
                child: AnimatedBuilder(
                  animation: widget.client,
                  builder: (_, _) {
                    if (widget.client.loadingRemoteFiles) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    final files = widget.client.remoteFiles;
                    if (files.isEmpty) {
                      return const Center(
                        child: Text(
                          'Remote NeuroDesk folder is empty.\nUse "Send Files" to transfer images, videos, docs, or APKs.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: NeuroColors.textMuted),
                        ),
                      );
                    }
                    return ListView.builder(
                      itemCount: files.length,
                      itemBuilder: (_, i) {
                        final item = files[i];
                        final isDir = item['isDir'] == true;
                        final name = item['name'] as String? ?? '';
                        return ListTile(
                          leading: Icon(
                            isDir ? Icons.folder_rounded : Icons.insert_drive_file_outlined,
                            color: isDir ? NeuroColors.amber : NeuroColors.cyan,
                          ),
                          title: Text(name),
                          trailing: IconButton(
                            icon: const Icon(Icons.delete_outline_rounded,
                                color: NeuroColors.rose, size: 20),
                            onPressed: () =>
                                widget.client.sendRemoteFsOp('delete', path: name),
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openMoreActionsSheet() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: NeuroColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Remote Device Actions & View',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                _ActionChipButton(
                  icon: widget.client.inputMode == InputControlMode.touchpadMouse
                      ? Icons.touch_app_rounded
                      : Icons.mouse_rounded,
                  label: widget.client.inputMode == InputControlMode.touchpadMouse
                      ? 'Direct Touch'
                      : 'Touchpad Mode',
                  onTap: () {
                    Navigator.pop(ctx);
                    widget.client.setInputMode(
                      widget.client.inputMode == InputControlMode.touchpadMouse
                          ? InputControlMode.directTouch
                          : InputControlMode.touchpadMouse,
                    );
                  },
                ),
                _ActionChipButton(
                  icon: Icons.screen_rotation_rounded,
                  label: _isLandscape ? 'Portrait' : 'Landscape',
                  onTap: () {
                    Navigator.pop(ctx);
                    _toggleOrientation();
                  },
                ),
                _ActionChipButton(
                  icon: _fullscreen
                      ? Icons.fullscreen_exit_rounded
                      : Icons.fullscreen_rounded,
                  label: _fullscreen ? 'Exit Full' : 'Fullscreen',
                  onTap: () {
                    Navigator.pop(ctx);
                    _toggleFullscreen();
                  },
                ),
                _ActionChipButton(
                  icon: Icons.aspect_ratio_rounded,
                  label: _scaleMode == ScreenScaleMode.fitToScreen
                      ? 'Original Res'
                      : 'Fit Screen',
                  onTap: () {
                    Navigator.pop(ctx);
                    setState(() {
                      _scaleMode = _scaleMode == ScreenScaleMode.fitToScreen
                          ? ScreenScaleMode.originalResolution
                          : ScreenScaleMode.fitToScreen;
                      _zoomController.value = Matrix4.identity();
                    });
                  },
                ),
                _ActionChipButton(
                  icon: Icons.camera_alt_outlined,
                  label: 'Screenshot',
                  onTap: () async {
                    Navigator.pop(ctx);
                    final uri = await widget.client.captureScreenshot();
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            uri != null
                                ? 'Screenshot saved to Gallery!'
                                : 'No frame available yet.',
                          ),
                        ),
                      );
                    }
                  },
                ),
                _ActionChipButton(
                  icon: widget.client.isRecording
                      ? Icons.stop_circle_outlined
                      : Icons.fiber_manual_record_rounded,
                  label: widget.client.isRecording ? 'Stop Rec' : 'Record',
                  onTap: () async {
                    Navigator.pop(ctx);
                    if (widget.client.isRecording) {
                      final entry = await widget.client.stopAndSaveRecording();
                      if (mounted && entry != null) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('Recording saved (${entry.frameCount} frames)'),
                          ),
                        );
                      }
                    } else {
                      await widget.client.startRecording();
                    }
                  },
                ),
                _ActionChipButton(
                  icon: Icons.volume_up_rounded,
                  label: 'Vol +',
                  onTap: () => widget.client.sendVolume('up'),
                ),
                _ActionChipButton(
                  icon: Icons.volume_down_rounded,
                  label: 'Vol -',
                  onTap: () => widget.client.sendVolume('down'),
                ),
                _ActionChipButton(
                  icon: widget.client.audioMuted
                      ? Icons.volume_off_rounded
                      : Icons.headset_rounded,
                  label: widget.client.audioMuted ? 'Unmute' : 'Mute',
                  onTap: widget.client.toggleAudioMute,
                ),
                _ActionChipButton(
                  icon: Icons.lock_outline_rounded,
                  label: 'Lock Screen',
                  onTap: () {
                    Navigator.pop(ctx);
                    widget.client.sendGlobalAction('LOCK_SCREEN');
                  },
                ),
                _ActionChipButton(
                  icon: Icons.power_settings_new_rounded,
                  label: 'Power Menu',
                  onTap: () {
                    Navigator.pop(ctx);
                    widget.client.sendGlobalAction('POWER_DIALOG');
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final session = widget.client.activeSession;
    if (session == null) {
      return const Scaffold(backgroundColor: NeuroColors.bg);
    }

    final aspectRatio = (session.screenWidth > 0 && session.screenHeight > 0)
        ? session.screenWidth / session.screenHeight
        : 9 / 19.5;
    final canControl = session.grantedPermissions.remoteControl;
    final canNav = session.grantedPermissions.navigationKeys || canControl;
    final isTouchpad = widget.client.inputMode == InputControlMode.touchpadMouse;

    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Stack(
          children: [
            // Interactive Pinch-to-Zoom + Remote Screen
            Center(
              child: InteractiveViewer(
                transformationController: _zoomController,
                minScale: 1.0,
                maxScale: 4.0,
                child: AspectRatio(
                  aspectRatio: aspectRatio,
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final w = constraints.maxWidth;
                      final h = constraints.maxHeight;

                      return GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTapUp: canControl
                            ? (details) {
                                final nx = isTouchpad
                                    ? _cursorPos.dx
                                    : (details.localPosition.dx / w).clamp(0.0, 1.0);
                                final ny = isTouchpad
                                    ? _cursorPos.dy
                                    : (details.localPosition.dy / h).clamp(0.0, 1.0);
                                _showTapFeedback(Offset(nx * w, ny * h));
                                widget.client.sendTap(nx, ny);
                              }
                            : null,
                        onDoubleTap: canControl && isTouchpad
                            ? () => widget.client
                                .sendDoubleTap(_cursorPos.dx, _cursorPos.dy)
                            : null,
                        onLongPressStart: canControl
                            ? (details) {
                                final nx = isTouchpad
                                    ? _cursorPos.dx
                                    : (details.localPosition.dx / w).clamp(0.0, 1.0);
                                final ny = isTouchpad
                                    ? _cursorPos.dy
                                    : (details.localPosition.dy / h).clamp(0.0, 1.0);
                                _showTapFeedback(Offset(nx * w, ny * h));
                                widget.client.sendLongPress(nx, ny);
                              }
                            : null,
                        onPanStart: canControl
                            ? (details) {
                                _panStartLocal = details.localPosition;
                                _lastPanLocal = details.localPosition;
                                _panStartTime = DateTime.now();
                              }
                            : null,
                        onPanUpdate: canControl
                            ? (details) {
                                if (isTouchpad) {
                                  final sens = widget.client.mouseSensitivity;
                                  setState(() {
                                    _cursorPos = Offset(
                                      (_cursorPos.dx + (details.delta.dx * sens / w))
                                          .clamp(0.0, 1.0),
                                      (_cursorPos.dy + (details.delta.dy * sens / h))
                                          .clamp(0.0, 1.0),
                                    );
                                  });
                                } else {
                                  _lastPanLocal = details.localPosition;
                                }
                              }
                            : null,
                        onPanEnd: canControl
                            ? (_) {
                                if (!isTouchpad) {
                                  final start = _panStartLocal;
                                  final last = _lastPanLocal;
                                  final startTime = _panStartTime;
                                  if (start != null && last != null && startTime != null) {
                                    if ((last - start).distance > 18) {
                                      final dur = DateTime.now()
                                          .difference(startTime)
                                          .inMilliseconds
                                          .clamp(100, 1200);
                                      widget.client.sendSwipe(
                                        (start.dx / w).clamp(0.0, 1.0),
                                        (start.dy / h).clamp(0.0, 1.0),
                                        (last.dx / w).clamp(0.0, 1.0),
                                        (last.dy / h).clamp(0.0, 1.0),
                                        durationMs: dur,
                                      );
                                    }
                                  }
                                }
                                _panStartLocal = null;
                                _lastPanLocal = null;
                                _panStartTime = null;
                              }
                            : null,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            ValueListenableBuilder<Uint8List?>(
                              valueListenable: widget.client.latestFrame,
                              builder: (context, frame, _) {
                                if (frame == null) {
                                  return Container(
                                    color: NeuroColors.bg,
                                    child: Column(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        const SizedBox(
                                          width: 32,
                                          height: 32,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2.5,
                                            color: NeuroColors.cyan,
                                          ),
                                        ),
                                        const SizedBox(height: 16),
                                        Text(
                                          'Awaiting video stream from ${session.peerName}...',
                                          style: const TextStyle(
                                            color: NeuroColors.textSecondary,
                                            fontSize: 13,
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                }
                                return Image.memory(
                                  frame,
                                  gaplessPlayback: true,
                                  fit: _scaleMode == ScreenScaleMode.originalResolution
                                      ? BoxFit.none
                                      : BoxFit.contain,
                                  filterQuality: FilterQuality.medium,
                                );
                              },
                            ),
                            if (_lastTapIndicator != null)
                              Positioned(
                                left: _lastTapIndicator!.dx - 16,
                                top: _lastTapIndicator!.dy - 16,
                                child: IgnorePointer(
                                  child: Container(
                                    width: 32,
                                    height: 32,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      border: Border.all(color: NeuroColors.cyan, width: 2),
                                      color: NeuroColors.cyan.withValues(alpha: 0.2),
                                    ),
                                  ),
                                ),
                              ),
                            if (isTouchpad)
                              Positioned(
                                left: (_cursorPos.dx * w) - 6,
                                top: (_cursorPos.dy * h) - 6,
                                child: const IgnorePointer(
                                  child: Icon(
                                    Icons.navigation_rounded,
                                    size: 22,
                                    color: NeuroColors.cyan,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),

            // Top Live Telemetry Bar
            Positioned(
              top: 10,
              left: 12,
              right: 12,
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                    decoration: BoxDecoration(
                      color: NeuroColors.surface.withValues(alpha: 0.9),
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: NeuroColors.borderHighlight),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: widget.client.isRecording
                                ? NeuroColors.rose
                                : NeuroColors.emerald,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '${session.peerName} • ${_formatDuration(widget.client.sessionElapsedSeconds)}',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: NeuroColors.textPrimary,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '${widget.client.currentFps}fps • ${widget.client.latencyMs}ms',
                          style: NeuroTheme.mono(
                            fontSize: 10.5,
                            color: NeuroColors.cyan,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Spacer(),
                  Material(
                    color: NeuroColors.rose.withValues(alpha: 0.92),
                    borderRadius: BorderRadius.circular(24),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(24),
                      onTap: () => widget.client.endActiveSession(),
                      child: const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.call_end_rounded, size: 15, color: Colors.white),
                            SizedBox(width: 6),
                            Text(
                              'End',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Bottom Floating Control Dock
            Positioned(
              bottom: 14,
              left: 14,
              right: 14,
              child: Center(
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: NeuroColors.surface.withValues(alpha: 0.92),
                    borderRadius: BorderRadius.circular(28),
                    border: Border.all(color: NeuroColors.borderHighlight),
                  ),
                  child: _dockExpanded
                      ? SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (canNav) ...[
                                _DockAction(
                                  icon: Icons.arrow_back_ios_new_rounded,
                                  label: 'Back',
                                  onTap: () => widget.client.sendGlobalAction('BACK'),
                                ),
                                _DockAction(
                                  icon: Icons.circle_outlined,
                                  label: 'Home',
                                  onTap: () => widget.client.sendGlobalAction('HOME'),
                                ),
                                _DockAction(
                                  icon: Icons.crop_square_rounded,
                                  label: 'Recents',
                                  onTap: () => widget.client.sendGlobalAction('RECENTS'),
                                ),
                              ],
                              if (canControl)
                                _DockAction(
                                  icon: Icons.keyboard_outlined,
                                  label: 'Keys',
                                  onTap: _openKeyboardSheet,
                                ),
                              if (session.grantedPermissions.fileTransfer)
                                _DockAction(
                                  icon: Icons.folder_copy_outlined,
                                  label: 'Files',
                                  onTap: _openFilesSheet,
                                ),
                              _DockAction(
                                icon: Icons.chat_bubble_outline_rounded,
                                label: 'Chat',
                                onTap: _openChatSheet,
                              ),
                              if (session.grantedPermissions.clipboard)
                                _DockAction(
                                  icon: Icons.content_paste_go_rounded,
                                  label: 'Paste',
                                  onTap: widget.client.syncClipboardToPeer,
                                ),
                              _DockAction(
                                icon: Icons.tune_rounded,
                                label: 'Tools',
                                onTap: _openMoreActionsSheet,
                              ),
                              IconButton(
                                icon: const Icon(
                                  Icons.keyboard_arrow_down_rounded,
                                  color: NeuroColors.textSecondary,
                                  size: 20,
                                ),
                                onPressed: () => setState(() => _dockExpanded = false),
                              ),
                            ],
                          ),
                        )
                      : InkWell(
                          onTap: () => setState(() => _dockExpanded = true),
                          borderRadius: BorderRadius.circular(24),
                          child: const Padding(
                            padding: EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.tune_rounded, size: 16, color: NeuroColors.cyan),
                                SizedBox(width: 6),
                                Text(
                                  'Controls',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                    color: NeuroColors.textPrimary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DockAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _DockAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 18, color: NeuroColors.textPrimary),
            const SizedBox(height: 2),
            Text(
              label,
              style: const TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w500,
                color: NeuroColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ActionChipButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _ActionChipButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ActionChip(
      avatar: Icon(icon, size: 17, color: NeuroColors.cyan),
      label: Text(label, style: const TextStyle(fontSize: 12.5)),
      onPressed: onTap,
    );
  }
}
