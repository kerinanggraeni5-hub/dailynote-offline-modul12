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
    // Form dipisah ke StatefulWidget sendiri (_NoteFormSheet) agar
    // TextEditingController ikut di-dispose saat bottom sheet ditutup.
    final message = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _NoteFormSheet(
        repo: widget.repo,
        userId: widget.userId,
        editItem: editItem,
      ),
    );
    if (message == null || !mounted) return;
    SnackbarHelper.showSuccess(context, message);
    await widget.onDataChanged();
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
        if (!mounted) return;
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

class _NoteFormSheet extends StatefulWidget {
  final NoteRepository repo;
  final String userId;
  final NoteItem? editItem;

  const _NoteFormSheet({
    required this.repo,
    required this.userId,
    this.editItem,
  });

  @override
  State<_NoteFormSheet> createState() => _NoteFormSheetState();
}

class _NoteFormSheetState extends State<_NoteFormSheet> {
  late final TextEditingController _judulCtrl;
  late final TextEditingController _isiCtrl;
  late DateTime _pickedDate;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final item = widget.editItem;
    _judulCtrl = TextEditingController(text: item?.judul ?? '');
    _isiCtrl = TextEditingController(text: item?.isi ?? '');
    _pickedDate = item != null
        ? DateTime.tryParse(item.tanggal) ?? DateTime.now()
        : DateTime.now();
  }

  @override
  void dispose() {
    _judulCtrl.dispose();
    _isiCtrl.dispose();
    super.dispose();
  }

  String get _dateStr => _pickedDate.toIso8601String().substring(0, 10);

  Future<void> _pickDate() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _pickedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (d != null && mounted) setState(() => _pickedDate = d);
  }

  Future<void> _save() async {
    if (_judulCtrl.text.trim().isEmpty || _isiCtrl.text.trim().isEmpty) {
      SnackbarHelper.showError(context, 'Judul dan isi catatan wajib diisi.');
      return;
    }
    setState(() => _saving = true);
    try {
      final item = widget.editItem;
      if (item == null) {
        await widget.repo.createNote(
          userId: widget.userId,
          judul: _judulCtrl.text,
          isi: _isiCtrl.text,
          tanggal: _dateStr,
        );
        if (mounted) {
          Navigator.pop(context, 'Catatan disimpan ke penyimpanan lokal.');
        }
      } else {
        await widget.repo.updateNote(
          item,
          judul: _judulCtrl.text,
          isi: _isiCtrl.text,
          tanggal: _dateStr,
        );
        if (mounted) Navigator.pop(context, 'Perubahan catatan disimpan.');
      }
    } catch (_) {
      if (mounted) {
        SnackbarHelper.showError(context, 'Gagal menyimpan catatan.');
        setState(() => _saving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // SingleChildScrollView mencegah overflow saat keyboard muncul
    // di layar kecil / mode landscape.
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        20, 20, 20, MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            widget.editItem == null ? 'Tambah Catatan' : 'Edit Catatan',
            style: Theme.of(context)
                .textTheme
                .titleLarge
                ?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _judulCtrl,
            maxLength: 100,
            decoration: const InputDecoration(
              labelText: 'Judul Catatan',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _isiCtrl,
            maxLines: 4,
            maxLength: 2000,
            decoration: const InputDecoration(
              labelText: 'Isi Catatan',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _saving ? null : _pickDate,
            icon: const Icon(Icons.calendar_today),
            label: Text('Tanggal: $_dateStr'),
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: _saving
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Simpan Catatan'),
          ),
        ],
      ),
    );
  }
}
