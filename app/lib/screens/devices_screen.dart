import 'package:flutter/material.dart';
import '../models/session_models.dart';
import '../services/neuro_client.dart';
import '../theme/neuro_theme.dart';

class DevicesScreen extends StatefulWidget {
  final NeuroClient client;

  const DevicesScreen({super.key, required this.client});

  @override
  State<DevicesScreen> createState() => _DevicesScreenState();
}

class _DevicesScreenState extends State<DevicesScreen> {
  String _search = '';
  String _selectedGroup = 'All';

  Future<void> _showAddOrEditDialog([SavedDevice? existing]) async {
    final idCtrl = TextEditingController(text: existing?.deviceId ?? '');
    final nameCtrl = TextEditingController(text: existing?.nickname ?? '');
    String group = existing?.group ?? 'Personal';
    bool isTrusted = existing?.isTrusted ?? false;
    bool isBlocked = existing?.isBlocked ?? false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          backgroundColor: NeuroColors.surface,
          title: Text(existing == null ? 'Add Remote Device' : 'Edit Device'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: idCtrl,
                  enabled: existing == null,
                  keyboardType: TextInputType.number,
                  style: NeuroTheme.mono(fontSize: 15),
                  decoration: const InputDecoration(labelText: '9-Digit NeuroDesk ID'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: 'Device Nickname'),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: group,
                  dropdownColor: NeuroColors.surfaceElevated,
                  decoration: const InputDecoration(labelText: 'Group'),
                  items: const [
                    DropdownMenuItem(value: 'Personal', child: Text('Personal')),
                    DropdownMenuItem(value: 'Work', child: Text('Work')),
                    DropdownMenuItem(value: 'Clients', child: Text('Clients')),
                  ],
                  onChanged: (v) => setLocal(() => group = v ?? 'Personal'),
                ),
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Trusted (Whitelist)', style: TextStyle(fontSize: 13.5)),
                  value: isTrusted,
                  onChanged: (v) => setLocal(() {
                    isTrusted = v;
                    if (v) isBlocked = false;
                  }),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Block Device (Blacklist)', style: TextStyle(fontSize: 13.5)),
                  value: isBlocked,
                  onChanged: (v) => setLocal(() {
                    isBlocked = v;
                    if (v) isTrusted = false;
                  }),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () {
                final cleanId = NeuroClient.normalizeId(idCtrl.text);
                if (cleanId.length != 9) return;
                widget.client.saveDevice(
                  SavedDevice(
                    deviceId: cleanId,
                    nickname: nameCtrl.text.trim().isEmpty
                        ? 'Device $cleanId'
                        : nameCtrl.text.trim(),
                    group: group,
                    isFavorite: existing?.isFavorite ?? false,
                    isTrusted: isTrusted,
                    isBlocked: isBlocked,
                    addedAt: existing?.addedAt ?? DateTime.now(),
                  ),
                );
                Navigator.pop(ctx);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: NeuroColors.cyan,
                foregroundColor: const Color(0xFF04121A),
              ),
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final devices = widget.client.savedDevices.where((d) {
      final matchesGroup = _selectedGroup == 'All' ||
          (_selectedGroup == 'Favorites' && d.isFavorite) ||
          d.group == _selectedGroup;
      final q = _search.trim().toLowerCase();
      final matchesQuery = q.isEmpty ||
          d.nickname.toLowerCase().contains(q) ||
          d.deviceId.contains(q);
      return matchesGroup && matchesQuery;
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Address Book'),
        actions: [
          IconButton(
            onPressed: widget.client.refreshSavedDevicesStatus,
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Refresh online status',
          ),
          IconButton(
            onPressed: () => _showAddOrEditDialog(),
            icon: const Icon(Icons.add_circle_outline_rounded, color: NeuroColors.cyan),
            tooltip: 'Add device',
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
            child: TextField(
              onChanged: (v) => setState(() => _search = v),
              decoration: const InputDecoration(
                hintText: 'Search by nickname or 9-digit ID...',
                prefixIcon: Icon(Icons.search_rounded),
              ),
            ),
          ),
          SizedBox(
            height: 36,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: ['All', 'Favorites', 'Personal', 'Work', 'Clients']
                  .map(
                    (g) => Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(g),
                        selected: _selectedGroup == g,
                        onSelected: (_) => setState(() => _selectedGroup = g),
                      ),
                    ),
                  )
                  .toList(),
            ),
          ),
          const SizedBox(height: 10),
          Expanded(
            child: devices.isEmpty
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.devices_rounded, size: 42, color: NeuroColors.textMuted),
                        const SizedBox(height: 10),
                        const Text(
                          'No saved devices',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 10),
                        ElevatedButton.icon(
                          onPressed: () => _showAddOrEditDialog(),
                          icon: const Icon(Icons.add_rounded),
                          label: const Text('Add New Device'),
                        ),
                      ],
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                    itemCount: devices.length,
                    itemBuilder: (context, index) {
                      final d = devices[index];
                      return Card(
                        margin: const EdgeInsets.only(bottom: 10),
                        child: ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 6,
                          ),
                          leading: Stack(
                            children: [
                              Container(
                                width: 42,
                                height: 42,
                                decoration: BoxDecoration(
                                  color: NeuroColors.surfaceElevated,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: const Icon(
                                  Icons.smartphone_rounded,
                                  color: NeuroColors.indigo,
                                ),
                              ),
                              Positioned(
                                right: 0,
                                bottom: 0,
                                child: Container(
                                  width: 11,
                                  height: 11,
                                  decoration: BoxDecoration(
                                    color: d.isOnline
                                        ? NeuroColors.emerald
                                        : NeuroColors.textMuted,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: NeuroColors.surface,
                                      width: 2,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          title: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  d.nickname,
                                  style: const TextStyle(fontWeight: FontWeight.w700),
                                ),
                              ),
                              if (d.isTrusted)
                                const Icon(Icons.verified_rounded,
                                    size: 16, color: NeuroColors.emerald),
                              if (d.isBlocked)
                                const Icon(Icons.block_rounded,
                                    size: 16, color: NeuroColors.rose),
                            ],
                          ),
                          subtitle: Text(
                            '${NeuroClient.formatId(d.deviceId)} • ${d.group}',
                            style: NeuroTheme.mono(
                              fontSize: 12,
                              color: NeuroColors.textMuted,
                            ),
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                icon: Icon(
                                  d.isFavorite
                                      ? Icons.star_rounded
                                      : Icons.star_border_rounded,
                                  color: d.isFavorite
                                      ? NeuroColors.amber
                                      : NeuroColors.textMuted,
                                ),
                                onPressed: () {
                                  widget.client.saveDevice(
                                    d.copyWith(isFavorite: !d.isFavorite),
                                  );
                                },
                              ),
                              PopupMenuButton<String>(
                                onSelected: (action) {
                                  if (action == 'connect') {
                                    widget.client.requestConnection(targetId: d.deviceId);
                                  } else if (action == 'edit') {
                                    _showAddOrEditDialog(d);
                                  } else if (action == 'delete') {
                                    widget.client.deleteSavedDevice(d.deviceId);
                                  }
                                },
                                itemBuilder: (_) => const [
                                  PopupMenuItem(value: 'connect', child: Text('Connect')),
                                  PopupMenuItem(value: 'edit', child: Text('Edit')),
                                  PopupMenuItem(value: 'delete', child: Text('Delete')),
                                ],
                              ),
                            ],
                          ),
                          onTap: () => widget.client.requestConnection(targetId: d.deviceId),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
