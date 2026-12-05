import 'package:flutter/material.dart';
import '../data/note_model.dart';

class MenuPage extends StatelessWidget {
  final String userEmail;
  final List<NoteItem> notes;
  final int pendingCount;
  final bool isOnline;
  final bool isSyncing;
  final VoidCallback onSyncPressed;
  final VoidCallback onOpenNotesTab;

  const MenuPage({
    super.key,
    required this.userEmail,
    required this.notes,
    required this.pendingCount,
    required this.isOnline,
    required this.isSyncing,
    required this.onSyncPressed,
    required this.onOpenNotesTab,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final recent = notes.take(3).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('DailyNote'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Chip(
              avatar: Icon(
                isOnline ? Icons.cloud_done : Icons.cloud_off,
                size: 16,
                color: isOnline ? colors.primary : colors.error,
              ),
              visualDensity: VisualDensity.compact,
              label: Text(
                isSyncing
                    ? 'Menyinkronkan...'
                    : (isOnline ? 'Online' : 'Offline'),
              ),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Halo, ${userEmail.split('@').first}!',
            style: Theme.of(context)
                .textTheme
                .headlineSmall
                ?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _StatCard(
                  label: 'Total Catatan',
                  value: '${notes.length}',
                  icon: Icons.description_outlined,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _StatCard(
                  label: 'Menunggu Sync',
                  value: '$pendingCount',
                  icon: Icons.sync_rounded,
                  highlight: pendingCount > 0,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: onOpenNotesTab,
                  icon: const Icon(Icons.add),
                  label: const Text('Catatan Baru'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton.tonalIcon(
                  onPressed: isSyncing ? null : onSyncPressed,
                  icon: const Icon(Icons.sync),
                  label: const Text('Sinkronkan'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          Text(
            'Catatan Terbaru',
            style: Theme.of(context)
                .textTheme
                .titleMedium
                ?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          if (recent.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(20),
                child: Text('Belum ada catatan. Mulai buat catatan pertama Anda.'),
              ),
            )
          else
            ...recent.map(
              (n) => Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  title: Text(
                    n.judul,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    '${n.tanggal} • ${n.isi}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: Icon(
                    n.dirty ? Icons.schedule : Icons.check_circle,
                    color: n.dirty ? Colors.orange : colors.primary,
                    size: 20,
                  ),
                  onTap: onOpenNotesTab,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final bool highlight;

  const _StatCard({
    required this.label,
    required this.value,
    required this.icon,
    this.highlight = false,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Card(
      color: highlight ? colors.tertiaryContainer : colors.surfaceContainerLow,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: colors.primary),
            const SizedBox(height: 10),
            Text(
              value,
              style: Theme.of(context)
                  .textTheme
                  .headlineMedium
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
            Text(label, style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
      ),
    );
  }
}
