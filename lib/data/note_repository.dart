import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';
import 'note_model.dart';

class NoteRepository {
  final SupabaseClient _supabase;
  final _uuid = const Uuid();
  Database? _db;

  NoteRepository(this._supabase);

  Future<void> initDatabase() async {
    final dbPath = p.join(await getDatabasesPath(), 'dailynote_offline.db');
    _db = await openDatabase(
      dbPath,
      version: 1,
      onCreate: (db, _) async {
        await db.execute('''
          CREATE TABLE catatan_lokal (
            user_id TEXT NOT NULL,
            id TEXT NOT NULL,
            judul TEXT NOT NULL,
            isi TEXT NOT NULL,
            tanggal TEXT NOT NULL,
            deleted INTEGER NOT NULL DEFAULT 0,
            dirty INTEGER NOT NULL DEFAULT 1,
            revision INTEGER NOT NULL DEFAULT 1,
            PRIMARY KEY (user_id, id)
          )
        ''');
      },
    );
  }

  Database get _database => _db!;

  Future<void> close() async {
    await _db?.close();
    _db = null;
  }

  Future<List<NoteItem>> getLocalNotes(String userId) async {
    final rows = await _database.query(
      'catatan_lokal',
      where: 'user_id = ? AND deleted = 0',
      whereArgs: [userId],
      orderBy: 'tanggal DESC, revision DESC',
    );
    return rows.map(NoteItem.fromSqlite).toList();
  }

  Future<int> countPending(String userId) async {
    final res = await _database.rawQuery(
      'SELECT COUNT(*) AS cnt FROM catatan_lokal WHERE user_id = ? AND dirty = 1',
      [userId],
    );
    return Sqflite.firstIntValue(res) ?? 0;
  }

  Future<NoteItem> createNote({
    required String userId,
    required String judul,
    required String isi,
    required String tanggal,
  }) async {
    final item = NoteItem(
      userId: userId,
      id: _uuid.v4(),
      judul: judul.trim(),
      isi: isi.trim(),
      tanggal: tanggal,
      deleted: false,
      dirty: true,
      revision: 1,
    );
    await _database.insert('catatan_lokal', item.toSqlite());
    return item;
  }

  Future<void> updateNote(NoteItem existing, {
    required String judul,
    required String isi,
    required String tanggal,
  }) async {
    await _database.update(
      'catatan_lokal',
      {
        'judul': judul.trim(),
        'isi': isi.trim(),
        'tanggal': tanggal,
        'dirty': 1,
        'revision': existing.revision + 1,
      },
      where: 'user_id = ? AND id = ?',
      whereArgs: [existing.userId, existing.id],
    );
  }

  Future<void> softDeleteNote(NoteItem item) async {
    await _database.update(
      'catatan_lokal',
      {'deleted': 1, 'dirty': 1, 'revision': item.revision + 1},
      where: 'user_id = ? AND id = ?',
      whereArgs: [item.userId, item.id],
    );
  }

  Future<void> restoreNote(NoteItem item) async {
    await _database.update(
      'catatan_lokal',
      {'deleted': 0, 'dirty': 1, 'revision': item.revision + 2},
      where: 'user_id = ? AND id = ?',
      whereArgs: [item.userId, item.id],
    );
  }

  Future<void> sync(String userId) async {
    // 1. Unggah baris dirty milik akun aktif
    final dirtyRows = await _database.query(
      'catatan_lokal',
      where: 'user_id = ? AND dirty = 1',
      whereArgs: [userId],
    );
    for (final row in dirtyRows) {
      final item = NoteItem.fromSqlite(row);
      await _supabase
          .from('catatan_offline')
          .upsert(item.toSupabase(), onConflict: 'user_id,id');
      // Bersihkan dirty hanya jika revision belum berubah saat upload
      await _database.update(
        'catatan_lokal',
        {'dirty': 0},
        where: 'user_id = ? AND id = ? AND revision = ?',
        whereArgs: [userId, item.id, item.revision],
      );
    }

    // 2. Unduh catatan cloud dan pertahankan baris lokal yang masih dirty
    final remote = await _supabase
        .from('catatan_offline')
        .select('user_id, id, judul, isi, tanggal, deleted')
        .eq('user_id', userId);

    await _database.transaction((txn) async {
      for (final r in remote) {
        final existing = await txn.query(
          'catatan_lokal',
          columns: ['dirty'],
          where: 'user_id = ? AND id = ?',
          whereArgs: [userId, r['id']],
        );
        if (existing.isNotEmpty && (existing.first['dirty'] as int) == 1) {
          continue; // Jangan timpa perubahan lokal yang belum terkirim
        }
        await txn.insert(
          'catatan_lokal',
          {
            'user_id': r['user_id'],
            'id': r['id'],
            'judul': r['judul'],
            'isi': r['isi'],
            'tanggal': r['tanggal'],
            'deleted': (r['deleted'] as bool) ? 1 : 0,
            'dirty': 0,
            'revision': 1,
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
    });
  }
}
