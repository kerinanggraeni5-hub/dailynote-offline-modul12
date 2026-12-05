import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart' show databaseFactory;
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'data/note_repository.dart';
import 'pages/auth_page.dart';
import 'pages/main_shell.dart';
import 'pages/splash_page.dart';

const String themeKey = 'dailynote_theme';
const String supabaseUrl = String.fromEnvironment('SUPABASE_URL');
const String supabaseKey = String.fromEnvironment('SUPABASE_KEY');

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  if (kIsWeb) {
    databaseFactory = databaseFactoryFfiWeb;
  }
  runApp(const DailyNoteApp());
}

class _AppBootstrap {
  final SharedPreferencesAsync prefs;
  final NoteRepository repo;
  final bool isDark;
  _AppBootstrap(this.prefs, this.repo, this.isDark);
}

class DailyNoteApp extends StatefulWidget {
  const DailyNoteApp({super.key});

  @override
  State<DailyNoteApp> createState() => _DailyNoteAppState();
}

class _DailyNoteAppState extends State<DailyNoteApp> {
  late final Future<_AppBootstrap> _initFuture;
  bool _isDark = false;
  SharedPreferencesAsync? _prefs;

  @override
  void initState() {
    super.initState();
    _initFuture = _initializeApp();
  }

  Future<_AppBootstrap> _initializeApp() async {
    if (supabaseUrl.isEmpty || supabaseKey.isEmpty) {
      throw Exception('SUPABASE_URL atau SUPABASE_KEY belum diatur.');
    }
    final prefs = SharedPreferencesAsync();
    final savedTheme = await prefs.getString(themeKey);
    final isDark = savedTheme == 'dark';

    await Supabase.initialize(url: supabaseUrl, anonKey: supabaseKey);
    final repo = NoteRepository(Supabase.instance.client);
    await repo.initDatabase();

    // Jeda singkat agar transisi Splash Screen terlihat halus
    await Future<void>.delayed(const Duration(milliseconds: 900));

    _prefs = prefs;
    _repo = repo;
    _isDark = isDark;
    return _AppBootstrap(prefs, repo, isDark);
  }

  NoteRepository? _repo;

  @override
  void dispose() {
    _repo?.close();
    super.dispose();
  }

  Future<void> _toggleTheme(bool darkValue) async {
    if (!mounted) return;
    setState(() => _isDark = darkValue);
    await _prefs?.setString(themeKey, darkValue ? 'dark' : 'light');
  }

  @override
  Widget build(BuildContext context) {
    final lightScheme = ColorScheme.fromSeed(
      seedColor: const Color(0xFF134E4A),
      brightness: Brightness.light,
    );
    final darkScheme = ColorScheme.fromSeed(
      seedColor: const Color(0xFF134E4A),
      brightness: Brightness.dark,
    );

    return MaterialApp(
      title: 'DailyNote',
      debugShowCheckedModeBanner: false,
      themeMode: _isDark ? ThemeMode.dark : ThemeMode.light,
      theme: ThemeData(useMaterial3: true, colorScheme: lightScheme),
      darkTheme: ThemeData(useMaterial3: true, colorScheme: darkScheme),
      home: FutureBuilder<_AppBootstrap>(
        future: _initFuture,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const SplashPage();
          }
          if (snap.hasError || !snap.hasData) {
            return SplashPage(errorMessage: snap.error.toString());
          }
          final boot = snap.data!;
          return StreamBuilder<AuthState>(
            stream: Supabase.instance.client.auth.onAuthStateChange,
            builder: (context, _) {
              final session = Supabase.instance.client.auth.currentSession;
              if (session == null) {
                return const AuthPage();
              }
              return MainShell(
                key: ValueKey(session.user.id),
                repo: boot.repo,
                user: session.user,
                isDark: _isDark,
                onThemeChanged: _toggleTheme,
              );
            },
          );
        },
      ),
    );
  }
}
