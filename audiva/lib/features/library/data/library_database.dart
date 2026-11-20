import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

class LibraryDatabase {
  LibraryDatabase._();
  static final LibraryDatabase instance = LibraryDatabase._();
  Future<Database>? _database;
  Future<Database> get database => _database ??= _open();
  Future<Database> _open() async {
    final root = await getApplicationSupportDirectory();
    return openDatabase(
      p.join(root.path, 'audiva_local.db'),
      version: 2,
      onCreate: (db, _) async {
        await db.execute(
          'CREATE TABLE tracks(id TEXT PRIMARY KEY, path TEXT NOT NULL UNIQUE, title TEXT NOT NULL, artist TEXT NOT NULL DEFAULT \'\', album TEXT NOT NULL DEFAULT \'\', genre TEXT NOT NULL DEFAULT \'\', duration_ms INTEGER NOT NULL DEFAULT 0, cover_path TEXT, lyrics TEXT NOT NULL DEFAULT \'\', bpm REAL, musical_key TEXT)',
        );
        await db.execute(
          'CREATE TABLE playlists(id TEXT PRIMARY KEY, name TEXT NOT NULL, created_at INTEGER NOT NULL)',
        );
        await db.execute(
          'CREATE TABLE playlist_tracks(playlist_id TEXT NOT NULL, track_id TEXT NOT NULL, position INTEGER NOT NULL, PRIMARY KEY(playlist_id, track_id), FOREIGN KEY(playlist_id) REFERENCES playlists(id) ON DELETE CASCADE, FOREIGN KEY(track_id) REFERENCES tracks(id) ON DELETE CASCADE)',
        );
        await db.execute(
          'CREATE TABLE favorites(track_id TEXT PRIMARY KEY REFERENCES tracks(id) ON DELETE CASCADE, added_at INTEGER NOT NULL)',
        );
        await db.execute(
          'CREATE TABLE play_history(id INTEGER PRIMARY KEY AUTOINCREMENT, track_id TEXT NOT NULL, played_at INTEGER NOT NULL, seconds_played INTEGER NOT NULL DEFAULT 0)',
        );
        await db.execute(
          'CREATE INDEX history_played_at ON play_history(played_at DESC)',
        );
        await db.execute(
          'CREATE INDEX playlist_position ON playlist_tracks(playlist_id, position)',
        );
        await db.execute(
          'CREATE TABLE lyrics_cache(track_id TEXT PRIMARY KEY, payload TEXT NOT NULL, fetched_at INTEGER NOT NULL, FOREIGN KEY(track_id) REFERENCES tracks(id) ON DELETE CASCADE)',
        );
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await db.execute('ALTER TABLE tracks ADD COLUMN bpm REAL');
          await db.execute('ALTER TABLE tracks ADD COLUMN musical_key TEXT');
          await db.execute(
            'CREATE TABLE lyrics_cache(track_id TEXT PRIMARY KEY, payload TEXT NOT NULL, fetched_at INTEGER NOT NULL, FOREIGN KEY(track_id) REFERENCES tracks(id) ON DELETE CASCADE)',
          );
        }
      },
      onConfigure: (db) async => db.execute('PRAGMA foreign_keys = ON'),
    );
  }
}
