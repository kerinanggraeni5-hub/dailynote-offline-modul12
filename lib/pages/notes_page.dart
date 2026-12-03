import 'package:flutter/material.dart';
import '../data/note_model.dart';
import '../data/note_repository.dart';
import '../utils/snackbar_helper.dart';

class NotesPage extends StatefulWidget {
  final NoteRepository repo;
  final String userId;
  final List<NoteItem> notes;
  final int pendingCount;
  final bool isSyncing;
  final Future<void> Function() onDataChanged;
  final VoidCallback onSyncPressed;

  const NotesPage({
    super.key,
    required this.repo,
    required this.userId,
    required this.notes,
    required this.pendingCount,
    required this.isSyncing,
    required this.onDataChanged,
    required this.onSyncPressed,
  });

  @override
  State<NotesPage> createState() => _NotesPageState();
}

class _NotesPageState extends State<NotesPage> {
  String _query = '';

  Future<void> _openForm({NoteItem? editItem}) async {
    final judulCtrl = TextEditingController(text: editItem?.judul ?? '');
    final isiCtrl = TextEditingController(text: editItem?.isi ?? '');
    DateTime pickedDate = editItem != null
        ? DateTime.tryParse(editItem.tanggal) ?? DateTime.now()
        : DateTime.now();

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheetCtx) => StatefulBuilder(
        builder: (sheetCtx, setSheetState) {
          final dateStr = pickedDate.toIso8601String().substring(0, 10);
          return Padding(
            padding: EdgeInsets.fromLTRB(
              20, 20, 20, MediaQuery.of(sheetCtx).viewInsets.bottom + 20,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  editItem == null ? 'Tambah Catatan' : 'Edit Catatan',
                  style: Theme.of(sheetCtx)
                      .textTheme
                      .titleLarge
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: judulCtrl,
                  maxLength: 100,
                  decoration: const InputDecoration(
                    labelText: 'Judul Catatan',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: isiCtrl,
                  maxLines: 4,
                  maxLength: 2000,
                  decoration: const InputDecoration(
                    labelText: 'Isi Catatan',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: () async {
                    final d = await showDatePicker(
                      context: sheetCtx,
                      initialDate: pickedDate,
                      firstDate: DateTime(2020),
                      lastDate: DateTime(2035),
                    );
                    if (d != null) setSheetState(() => pickedDate = d);
                  },
                  icon: const Icon(Icons.calendar_today),
                  label: Text('Tanggal: $dateStr'),
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: () async {
                    if (judulCtrl.text.trim().isEmpty ||
                        isiCtrl.text.trim().isEmpty) {
                      SnackbarHelper.showError(
                        context,
                        'Judul dan isi catatan wajib diisi.',
                      );
                      return;
                    }
                    if (editItem == null) {
                      await widget.repo.createNote(
                        userId: widget.userId,
                        judul: judulCtrl.text,
                        isi: isiCtrl.text,
                        tanggal: dateStr,
                      );
                      if (mounted) {
                        SnackbarHelper.showSuccess(
                          context,
                          'Catatan disimpan ke penyimpanan lokal.',
                        );
                      }
                    } else {
                      await widget.repo.updateNote(
                        editItem,
                        judul: judulCtrl.text,
                        isi: isiCtrl.text,
                        tanggal: dateStr,
                      );
                      if (mounted) {
                        SnackbarHelper.showInfo(
                          context,
                          'Perubahan catatan disimpan.',
                        );
                      }
                    }
                    if (sheetCtx.mounted) Navigator.pop(sheetCtx);
                    await widget.onDataChanged();
                  },
                  child: const Text('Simpan Catatan'),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Future<void> _deleteWithUndo(NoteItem item) async {
    await widget.repo.softDeleteNote(item);
    await widget.onDataChanged();
    if (!mounted) return;
    SnackbarHelper.showUndo(
      context,
      message: 'Catatan "${item.judul}" dihapus.',
      onUndo: () async {
        await widget.repo.restoreNote(item);
        await widget.onDataChanged();
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final filtered = widget.notes.where((n) {
      final q = _query.toLowerCase();
      return n.judul.toLowerCase().contains(q) ||
          n.isi.toLowerCase().contains(q);
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: Text('Daftar Catatan (${widget.pendingCount} pending)'),
        actions: [
          IconButton(
            tooltip: 'Sinkronkan',
            onPressed: widget.isSyncing ? null : widget.onSyncPressed,
            icon: const Icon(Icons.sync),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _openForm(),
        child: const Icon(Icons.add),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: SearchBar(
              hintText: 'Cari catatan...',
              leading: const Icon(Icons.search),
              onChanged: (v) => setState(() => _query = v),
            ),
          ),
          Expanded(
            child: filtered.isEmpty
                ? const Center(child: Text('Tidak ada catatan ditemukan.'))
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 88),
                    itemCount: filtered.length,
                    itemBuilder: (_, i) {
                      final note = filtered[i];
                      return Card(
                        margin: const EdgeInsets.only(bottom: 10),
                        child: ListTile(
                          title: Text(
                            note.judul,
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          subtitle: Text(
                            '${note.tanggal}\n${note.isi}',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          isThreeLine: true,
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                icon: const Icon(Icons.edit_outlined),
                                onPressed: () => _openForm(editItem: note),
                              ),
                              IconButton(
                                icon: const Icon(Icons.delete_outline),
                                onPressed: () => _deleteWithUndo(note),
                              ),
                            ],
                          ),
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
