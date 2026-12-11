import 'dart:io';
import 'package:flutter/material.dart';
import '../models/session_models.dart';
import '../services/native_bridge.dart';
import '../services/neuro_client.dart';
import '../theme/neuro_theme.dart';

class ActivityScreen extends StatefulWidget {
  final NeuroClient client;

  const ActivityScreen({super.key, required this.client});

  @override
  State<ActivityScreen> createState() => _ActivityScreenState();
}

class _ActivityScreenState extends State<ActivityScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabs;
  String? _localRoot;
  List<FileSystemEntity> _localItems = [];

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 4, vsync: this);
    _loadLocalFiles();
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  Future<void> _loadLocalFiles() async {
    final dirPath = await NativeBridge.getNeuroDeskDirectory();
    if (dirPath == null) return;
    final dir = Directory(dirPath);
    if (!await dir.exists()) await dir.create(recursive: true);
    final list = await dir.list().toList();
    if (mounted) {
      setState(() {
        _localRoot = dirPath;
        _localItems = list;
      });
    }
  }

  Future<void> _createFolder() async {
    if (_localRoot == null) return;
    final ctrl = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: NeuroColors.surface,
        title: const Text('Create Folder'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'Folder name'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            child: const Text('Create'),
          ),
        ],
      ),
    );
    if (name != null && name.isNotEmpty) {
      await Directory('$_localRoot/$name').create(recursive: true);
      _loadLocalFiles();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Activity & Files'),
        bottom: TabBar(
          controller: _tabs,
          isScrollable: true,
          indicatorColor: NeuroColors.cyan,
          labelColor: NeuroColors.cyan,
          unselectedLabelColor: NeuroColors.textMuted,
          tabs: const [
            Tab(text: 'Sessions'),
            Tab(text: 'Transfers'),
            Tab(text: 'Recordings'),
            Tab(text: 'Local Files'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabs,
        children: [
          // 1. Session History
          widget.client.sessionHistory.isEmpty
              ? const _EmptyTab(icon: Icons.history_rounded, text: 'No session history yet')
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: widget.client.sessionHistory.length,
                  itemBuilder: (_, i) {
                    final s = widget.client.sessionHistory[i];
                    return Card(
                      margin: const EdgeInsets.only(bottom: 10),
                      child: ListTile(
                        leading: Icon(
                          s.role == SessionRole.host
                              ? Icons.screen_share_outlined
                              : Icons.cast_connected_rounded,
                          color: NeuroColors.cyan,
                        ),
                        title: Text(s.peerName,
                            style: const TextStyle(fontWeight: FontWeight.w700)),
                        subtitle: Text(
                          '${NeuroClient.formatId(s.peerId)} • ${s.durationSeconds}s • ${s.role.name.toUpperCase()}',
                          style: NeuroTheme.mono(fontSize: 11.5, color: NeuroColors.textMuted),
                        ),
                        trailing: IconButton(
                          icon: const Icon(Icons.bolt_rounded, color: NeuroColors.cyan),
                          onPressed: () => widget.client.requestConnection(targetId: s.peerId),
                        ),
                      ),
                    );
                  },
                ),

          // 2. File Transfers
          widget.client.transfers.isEmpty
              ? const _EmptyTab(icon: Icons.swap_vert_rounded, text: 'No file transfers yet')
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: widget.client.transfers.length,
                  itemBuilder: (_, i) {
                    final t = widget.client.transfers[i];
                    return Card(
                      margin: const EdgeInsets.only(bottom: 10),
                      child: ListTile(
                        leading: Icon(
                          t.isUpload ? Icons.upload_rounded : Icons.download_rounded,
                          color: NeuroColors.indigo,
                        ),
                        title: Text(t.fileName,
                            style: const TextStyle(fontWeight: FontWeight.w600)),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const SizedBox(height: 4),
                            LinearProgressIndicator(
                              value: t.progress,
                              color: NeuroColors.cyan,
                              backgroundColor: NeuroColors.border,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${t.status.name.toUpperCase()} • ${(t.bytesTransferred / 1024).toStringAsFixed(1)} / ${(t.fileSize / 1024).toStringAsFixed(1)} KB',
                              style: const TextStyle(fontSize: 11, color: NeuroColors.textMuted),
                            ),
                          ],
                        ),
                        trailing: t.status == TransferStatus.transferring
                            ? IconButton(
                                icon: const Icon(Icons.close_rounded, color: NeuroColors.rose),
                                onPressed: () => widget.client.cancelTransfer(t.transferId),
                              )
                            : null,
                      ),
                    );
                  },
                ),

          // 3. Recordings
          widget.client.recordingHistory.isEmpty
              ? const _EmptyTab(icon: Icons.videocam_outlined, text: 'No recordings saved yet')
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: widget.client.recordingHistory.length,
                  itemBuilder: (_, i) {
                    final r = widget.client.recordingHistory[i];
                    return Card(
                      margin: const EdgeInsets.only(bottom: 10),
                      child: ListTile(
                        leading: const Icon(Icons.movie_outlined, color: NeuroColors.emerald),
                        title: Text(r.peerName,
                            style: const TextStyle(fontWeight: FontWeight.w700)),
                        subtitle: Text(
                          '${r.durationSeconds}s • ${r.frameCount} frames\n${r.folderPath}',
                          style: const TextStyle(fontSize: 11.5, color: NeuroColors.textMuted),
                        ),
                      ),
                    );
                  },
                ),

          // 4. Local File Manager
          Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        _localRoot ?? 'NeuroDesk Storage',
                        style: NeuroTheme.mono(fontSize: 11, color: NeuroColors.textMuted),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    IconButton(
                      onPressed: _createFolder,
                      icon: const Icon(Icons.create_new_folder_outlined,
                          color: NeuroColors.cyan),
                      tooltip: 'New Folder',
                    ),
                    IconButton(
                      onPressed: _loadLocalFiles,
                      icon: const Icon(Icons.refresh_rounded),
                      tooltip: 'Refresh',
                    ),
                  ],
                ),
              ),
              Expanded(
                child: _localItems.isEmpty
                    ? const _EmptyTab(icon: Icons.folder_open_rounded, text: 'Folder is empty')
                    : ListView.builder(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        itemCount: _localItems.length,
                        itemBuilder: (_, i) {
                          final entity = _localItems[i];
                          final name =
                              entity.uri.pathSegments.where((e) => e.isNotEmpty).last;
                          final isDir = entity is Directory;
                          return Card(
                            margin: const EdgeInsets.only(bottom: 8),
                            child: ListTile(
                              leading: Icon(
                                isDir ? Icons.folder_rounded : Icons.insert_drive_file_outlined,
                                color: isDir ? NeuroColors.amber : NeuroColors.cyan,
                              ),
                              title: Text(name),
                              trailing: IconButton(
                                icon: const Icon(Icons.delete_outline_rounded,
                                    color: NeuroColors.rose, size: 20),
                                onPressed: () async {
                                  await entity.delete(recursive: true);
                                  _loadLocalFiles();
                                },
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _EmptyTab extends StatelessWidget {
  final IconData icon;
  final String text;
  const _EmptyTab({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 38, color: NeuroColors.textMuted),
          const SizedBox(height: 10),
          Text(text, style: const TextStyle(color: NeuroColors.textSecondary)),
        ],
      ),
    );
  }
}
