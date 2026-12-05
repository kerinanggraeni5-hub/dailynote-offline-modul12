import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../data/note_model.dart';
import '../data/note_repository.dart';
import '../utils/snackbar_helper.dart';
import 'menu_page.dart';
import 'notes_page.dart';
import 'profile_page.dart';

class MainShell extends StatefulWidget {
  final NoteRepository repo;
  final User user;
  final bool isDark;
  final ValueChanged<bool> onThemeChanged;

  const MainShell({
    super.key,
    required this.repo,
    required this.user,
    required this.isDark,
    required this.onThemeChanged,
  });

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> with WidgetsBindingObserver {
  int _selectedIndex = 0;
  List<NoteItem> _notes = [];
  int _pendingCount = 0;
  bool _isSyncing = false;
  bool _isOnline = true;
  StreamSubscription<List<ConnectivityResult>>? _connSub;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadLocalAndSync();
    _connSub = Connectivity().onConnectivityChanged.listen((results) {
      final online = !results.contains(ConnectivityResult.none);
      if (mounted) setState(() => _isOnline = online);
      if (online && mounted) _syncNow(silent: true);
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _connSub?.cancel();
    _connSub = null;
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      _syncNow(silent: true);
    }
  }

  Future<void> _loadLocal() async {
    if (!mounted) return;
    final notes = await widget.repo.getLocalNotes(widget.user.id);
    final pending = await widget.repo.countPending(widget.user.id);
    if (mounted) {
      setState(() {
        _notes = notes;
        _pendingCount = pending;
      });
    }
  }

  Future<void> _loadLocalAndSync() async {
    await _loadLocal();
    if (!mounted) return;
    await _syncNow(silent: true);
  }

  Future<void> _syncNow({bool silent = false}) async {
    // Cegah setState setelah widget di-dispose (mis. sync dipicu
    // listener koneksi / lifecycle / UNDO setelah pengguna logout).
    if (_isSyncing || !mounted) return;
    setState(() => _isSyncing = true);
    try {
      await widget.repo.sync(widget.user.id);
      await _loadLocal();
      if (mounted && !silent) {
        SnackbarHelper.showSuccess(context, 'Sinkronisasi ke cloud berhasil.');
      }
    } catch (_) {
      await _loadLocal();
      if (mounted && !silent) {
        SnackbarHelper.showError(
          context,
          'Sinkronisasi tertunda. Data tetap aman di perangkat.',
        );
      }
    } finally {
      if (mounted) setState(() => _isSyncing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _selectedIndex,
        children: [
          MenuPage(
            userEmail: widget.user.email ?? '-',
            notes: _notes,
            pendingCount: _pendingCount,
            isOnline: _isOnline,
            isSyncing: _isSyncing,
            onSyncPressed: () => _syncNow(silent: false),
            onOpenNotesTab: () => setState(() => _selectedIndex = 1),
          ),
          NotesPage(
            repo: widget.repo,
            userId: widget.user.id,
            notes: _notes,
            pendingCount: _pendingCount,
            isSyncing: _isSyncing,
            onDataChanged: _loadLocalAndSync,
            onSyncPressed: () => _syncNow(silent: false),
          ),
          ProfilePage(
            user: widget.user,
            totalNotes: _notes.length,
            pendingCount: _pendingCount,
            isDark: widget.isDark,
            isSyncing: _isSyncing,
            onThemeChanged: widget.onThemeChanged,
            onSyncPressed: () => _syncNow(silent: false),
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (idx) => setState(() => _selectedIndex = idx),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home_rounded),
            label: 'Beranda',
          ),
          NavigationDestination(
            icon: Icon(Icons.note_alt_outlined),
            selectedIcon: Icon(Icons.note_alt_rounded),
            label: 'Catatan',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person_rounded),
            label: 'Profil',
          ),
        ],
      ),
    );
  }
}
