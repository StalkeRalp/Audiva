import 'dart:io';
import 'package:audio_metadata_reader/audio_metadata_reader.dart';
import 'package:dir_picker/dir_picker.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';
import '../domain/local_track.dart';
import '../domain/library_repository.dart';
import 'library_database.dart';

class LocalLibraryRepository implements LibraryRepository {
  LocalLibraryRepository(this._db);
  final LibraryDatabase _db;
  static const _native = MethodChannel('audiva/local_files');
  static const _audioExtensions = {
    'mp3',
    'm4a',
    'aac',
    'wav',
    'flac',
    'ogg',
    'opus',
    'wma',
    'aiff',
  };

  @override
  Future<List<LocalTrack>> tracks({String query = ''}) async {
    final db = await _db.database;
    final q = '%${query.trim()}%';
    final rows = await db.query(
      'tracks',
      where: query.trim().isEmpty
          ? null
          : 'title LIKE ? OR artist LIKE ? OR album LIKE ? OR genre LIKE ?',
      whereArgs: query.trim().isEmpty ? null : [q, q, q, q],
      orderBy: 'artist COLLATE NOCASE, title COLLATE NOCASE',
    );
    return rows.map(LocalTrack.fromMap).toList();
  }

  @override
  Future<List<LocalTrack>> tracksByIds(List<String> ids) async {
    if (ids.isEmpty) return [];
    final rows = await (await _db.database).query(
      'tracks',
      where: 'id IN (${List.filled(ids.length, '?').join(',')})',
      whereArgs: ids,
    );
    final byId = {
      for (final row in rows) row['id'] as String: LocalTrack.fromMap(row),
    };
    return ids.where(byId.containsKey).map((id) => byId[id]!).toList();
  }

  @override
  Future<List<LocalTrack>> importFiles() async {
    final selection = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: _audioExtensions.toList(),
    );
    return _copyAndIndex(
      selection
          .where((f) => f.path != null)
          .map((f) => (File(f.path!), f.name, f.path!))
          .toList(),
    );
  }

  @override
  Future<List<LocalTrack>> importFolder() async {
    final location = await DirPicker.pick(
      options: const PickOptions.android(shouldPersist: true),
    );
    if (location == null) return [];
    final token = await DirPicker.persist(location);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('audiva_music_folder_token', token);
    final files = <(File, String, String)>[];
    await for (final entry in DirPicker.streamEntries(
      location,
      recursive: true,
    )) {
      if (entry.isDirectory ||
          !_audioExtensions.contains(
            p.extension(entry.name).replaceFirst('.', '').toLowerCase(),
          )) {
        continue;
      }
      final uri = entry.uri;
      if (uri == null) continue;
      final destinationName =
          '${DateTime.now().microsecondsSinceEpoch}_${p.basename(entry.name)}';
      final destination = p.join(
        (await getTemporaryDirectory()).path,
        destinationName,
      );
      try {
        if (uri.scheme == 'file') {
          files.add((File.fromUri(uri), entry.name, uri.toString()));
        } else {
          await _native.invokeMethod<void>('copyContentUri', {
            'uri': uri.toString(),
            'destination': destination,
          });
          files.add((File(destination), entry.name, uri.toString()));
        }
      } on PlatformException {
        // Skip files inaccessible under the granted directory permission.
      }
    }
    final imported = await _copyAndIndex(files);
    for (final (file, _, _) in files) {
      if (file.path.contains('${p.separator}cache${p.separator}')) {
        try {
          await file.delete();
        } catch (_) {}
      }
    }
    if (imported.isNotEmpty) {
      final rawName = Uri.decodeComponent(
        location.uri?.pathSegments.lastOrNull ?? 'Ma musique',
      );
      final folderName = rawName.replaceFirst(RegExp(r'^[^:]+:'), '').trim();
      await createPlaylist(
        folderName.isEmpty ? 'Dossier importé' : folderName,
        imported,
      );
    }
    return imported;
  }

  Future<List<LocalTrack>> _copyAndIndex(
    List<(File, String, String)> sources,
  ) async {
    final support = await getApplicationSupportDirectory();
    final musicDir = Directory(p.join(support.path, 'music'))
      ..createSync(recursive: true);
    final db = await _db.database;
    final result = <LocalTrack>[];
    for (final (source, fileName, identity) in sources) {
      try {
        if (!await source.exists()) continue;
        final ext = p.extension(fileName);
        final stableId = _stableHash(identity);
        final existing = await db.query(
          'tracks',
          where: 'id = ?',
          whereArgs: [stableId],
          limit: 1,
        );
        if (existing.isNotEmpty) {
          final oldTrack = LocalTrack.fromMap(existing.first);
          final oldFile = File(oldTrack.path);
          if (await oldFile.exists() &&
              await oldFile.length() == await source.length()) {
            result.add(oldTrack);
            continue;
          }
          await db.delete('tracks', where: 'id = ?', whereArgs: [stableId]);
          for (final path in [
            oldTrack.path,
            oldTrack.coverPath,
          ].whereType<String>()) {
            try {
              await File(path).delete();
            } catch (_) {}
          }
        }
        final copiedPath = p.join(
          musicDir.path,
          '${stableId}_${p.basenameWithoutExtension(fileName)}$ext',
        );
        final copied = await source.copy(copiedPath);
        String title = p.basenameWithoutExtension(fileName),
            artist = '',
            album = '',
            genre = '',
            lyrics = '';
        double? bpm;
        String? musicalKey;
        int duration = 0;
        String? coverPath;
        try {
          final metadata = readMetadata(copied, getImage: true);
          if ((metadata.title ?? '').trim().isNotEmpty) {
            title = metadata.title!.trim();
          }
          artist = metadata.artist ?? '';
          album = metadata.album ?? '';
          genre = metadata.genres.join(', ');
          duration = metadata.duration?.inMilliseconds ?? 0;
          lyrics = metadata.lyrics ?? '';
          final picture = metadata.pictures
              .where((image) => image.bytes.isNotEmpty)
              .firstOrNull;
          if (picture != null) {
            final cover = File(
              p.join(
                support.path,
                'covers',
                '$stableId.${picture.mimetype.contains('png') ? 'png' : 'jpg'}',
              ),
            );
            await cover.parent.create(recursive: true);
            await cover.writeAsBytes(picture.bytes, flush: true);
            coverPath = cover.path;
          }
          if (p.extension(fileName).toLowerCase() == '.mp3') {
            final detailed = readAllMetadata(copied, getImage: false);
            if (detailed is Mp3Metadata) {
              bpm = double.tryParse(detailed.bpm ?? '');
              musicalKey = detailed.initialKey;
            }
          }
        } catch (_) {
          /* Some valid audio files have no readable tags. */
        }
        final track = LocalTrack(
          id: stableId,
          path: copied.path,
          title: title,
          artist: artist,
          album: album,
          genre: genre,
          durationMs: duration,
          coverPath: coverPath,
          lyrics: lyrics,
          bpm: bpm,
          musicalKey: musicalKey,
        );
        await db.insert(
          'tracks',
          track.toMap(),
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
        result.add(track);
      } catch (_) {
        /* Keep importing the remaining selected files. */
      }
    }
    return result;
  }

  @override
  Future<void> toggleFavorite(LocalTrack track) async {
    final db = await _db.database;
    if (await isFavorite(track.id)) {
      await db.delete(
        'favorites',
        where: 'track_id = ?',
        whereArgs: [track.id],
      );
    } else {
      await db.insert('favorites', {
        'track_id': track.id,
        'added_at': DateTime.now().millisecondsSinceEpoch,
      }, conflictAlgorithm: ConflictAlgorithm.ignore);
    }
  }

  @override
  Future<bool> isFavorite(String id) async => (await (await _db.database).query(
    'favorites',
    where: 'track_id = ?',
    whereArgs: [id],
  )).isNotEmpty;
  @override
  Future<List<LocalTrack>> favorites() async {
    final rows = await (await _db.database).rawQuery(
      'SELECT tracks.* FROM tracks JOIN favorites ON favorites.track_id = tracks.id ORDER BY favorites.added_at DESC',
    );
    return rows.map(LocalTrack.fromMap).toList();
  }

  @override
  Future<void> createPlaylist(String name, List<LocalTrack> tracks) async {
    final db = await _db.database;
    final id = DateTime.now().microsecondsSinceEpoch.toString();
    await db.transaction((txn) async {
      await txn.insert('playlists', {
        'id': id,
        'name': name,
        'created_at': DateTime.now().millisecondsSinceEpoch,
      });
      for (var i = 0; i < tracks.length; i++) {
        await txn.insert('playlist_tracks', {
          'playlist_id': id,
          'track_id': tracks[i].id,
          'position': i,
        }, conflictAlgorithm: ConflictAlgorithm.ignore);
      }
    });
  }

  @override
  Future<List<String>> playlistNames() async =>
      (await (await _db.database).query(
        'playlists',
        columns: ['name'],
        orderBy: 'created_at DESC',
      )).map((r) => r['name']! as String).toList();
  @override
  Future<List<LocalTrack>> playlistTracks(String name) async {
    final rows = await (await _db.database).rawQuery(
      'SELECT tracks.* FROM tracks JOIN playlist_tracks ON playlist_tracks.track_id = tracks.id JOIN playlists ON playlists.id = playlist_tracks.playlist_id WHERE playlists.name = ? ORDER BY playlist_tracks.position',
      [name],
    );
    return rows.map(LocalTrack.fromMap).toList();
  }

  @override
  Future<void> deleteTrack(String id) async {
    final db = await _db.database;
    final rows = await db.query(
      'tracks',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return;
    final track = LocalTrack.fromMap(rows.first);
    await db.transaction((txn) async {
      await txn.delete('favorites', where: 'track_id = ?', whereArgs: [id]);
      await txn.delete(
        'playlist_tracks',
        where: 'track_id = ?',
        whereArgs: [id],
      );
      await txn.delete('lyrics_cache', where: 'track_id = ?', whereArgs: [id]);
      await txn.delete('play_history', where: 'track_id = ?', whereArgs: [id]);
      await txn.delete('tracks', where: 'id = ?', whereArgs: [id]);
    });
    for (final path in [track.path, track.coverPath].whereType<String>()) {
      try {
        await File(path).delete();
      } catch (_) {}
    }
  }

  @override
  Future<void> clearLibrary() async {
    final db = await _db.database;
    await db.transaction((txn) async {
      await txn.delete('play_history');
      await txn.delete('favorites');
      await txn.delete('playlist_tracks');
      await txn.delete('lyrics_cache');
      await txn.delete('playlists');
      await txn.delete('tracks');
    });
    final support = await getApplicationSupportDirectory();
    for (final folder in ['music', 'covers']) {
      final dir = Directory(p.join(support.path, folder));
      if (await dir.exists()) await dir.delete(recursive: true);
    }
  }

  @override
  Future<void> renamePlaylist(String oldName, String newName) async {
    final value = newName.trim();
    if (value.isEmpty) return;
    await (await _db.database).update(
      'playlists',
      {'name': value},
      where: 'name = ?',
      whereArgs: [oldName],
    );
  }

  @override
  Future<void> deletePlaylist(String name) async {
    await (await _db.database).delete(
      'playlists',
      where: 'name = ?',
      whereArgs: [name],
    );
  }

  @override
  Future<void> removeTrackFromPlaylist(String name, String trackId) async {
    final db = await _db.database;
    await db.delete(
      'playlist_tracks',
      where:
          'playlist_id IN (SELECT id FROM playlists WHERE name = ?) AND track_id = ?',
      whereArgs: [name, trackId],
    );
    final ids = await db.query(
      'playlists',
      columns: ['id'],
      where: 'name = ?',
      whereArgs: [name],
    );
    for (final row in ids) {
      final id = row['id'] as String;
      final tracks = await db.query(
        'playlist_tracks',
        columns: ['track_id'],
        where: 'playlist_id = ?',
        whereArgs: [id],
        orderBy: 'position',
      );
      for (var i = 0; i < tracks.length; i++) {
        await db.update(
          'playlist_tracks',
          {'position': i},
          where: 'playlist_id = ? AND track_id = ?',
          whereArgs: [id, tracks[i]['track_id']],
        );
      }
    }
  }

  @override
  Future<void> addTracksToPlaylist(String name, List<LocalTrack> tracks) async {
    final db = await _db.database;
    final playlists = await db.query(
      'playlists',
      columns: ['id'],
      where: 'name = ?',
      whereArgs: [name],
    );
    for (final playlist in playlists) {
      final id = playlist['id'] as String;
      final count =
          Sqflite.firstIntValue(
            await db.rawQuery(
              'SELECT COUNT(*) FROM playlist_tracks WHERE playlist_id = ?',
              [id],
            ),
          ) ??
          0;
      for (var i = 0; i < tracks.length; i++) {
        await db.insert('playlist_tracks', {
          'playlist_id': id,
          'track_id': tracks[i].id,
          'position': count + i,
        }, conflictAlgorithm: ConflictAlgorithm.ignore);
      }
    }
  }

  @override
  Future<void> rescanSavedFolder() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('audiva_music_folder_token');
    if (token == null) {
      throw StateError('Aucun dossier musical enregistré sur cet appareil.');
    }
    final location = await DirPicker.restore(token);
    if (location == null) {
      throw StateError(
        'L’accès au dossier a expiré. Réimportez-le pour autoriser Audiva.',
      );
    }
    final sources = <(File, String, String)>[];
    await for (final entry in DirPicker.streamEntries(
      location,
      recursive: true,
    )) {
      if (entry.isDirectory ||
          !_audioExtensions.contains(
            p.extension(entry.name).replaceFirst('.', '').toLowerCase(),
          )) {
        continue;
      }
      final uri = entry.uri;
      if (uri == null) continue;
      if (uri.scheme == 'file') {
        sources.add((File.fromUri(uri), entry.name, uri.toString()));
      } else {
        final temp = p.join(
          (await getTemporaryDirectory()).path,
          '${DateTime.now().microsecondsSinceEpoch}_${p.basename(entry.name)}',
        );
        try {
          await _native.invokeMethod<void>('copyContentUri', {
            'uri': uri.toString(),
            'destination': temp,
          });
          sources.add((File(temp), entry.name, uri.toString()));
        } on PlatformException catch (_) {
          // Keep the rest of the selected folder available if one item fails.
        }
      }
    }
    await _copyAndIndex(sources);
    for (final (file, _, _) in sources) {
      if (file.path.contains('${p.separator}cache${p.separator}')) {
        try {
          await file.delete();
        } catch (_) {}
      }
    }
  }

  @override
  Future<void> recordPlay(LocalTrack track) async =>
      (await _db.database).insert('play_history', {
        'track_id': track.id,
        'played_at': DateTime.now().millisecondsSinceEpoch,
      });
  @override
  Future<int> countPlays() async =>
      Sqflite.firstIntValue(
        await (await _db.database).rawQuery(
          'SELECT COUNT(*) FROM play_history',
        ),
      ) ??
      0;
  @override
  Future<List<Map<String, Object?>>> listeningEvents({int? since}) async {
    final db = await _db.database;
    return db.rawQuery(
      'SELECT h.id, h.track_id, h.played_at, h.seconds_played, t.title, t.artist, t.album, t.genre, t.cover_path FROM play_history h LEFT JOIN tracks t ON t.id = h.track_id ${since == null ? '' : 'WHERE h.played_at >= ?'} ORDER BY h.played_at DESC',
      since == null ? null : [since],
    );
  }

  @override
  Future<void> updateLatestPlayDuration(String trackId, int seconds) async {
    final db = await _db.database;
    final row = await db.query(
      'play_history',
      columns: ['id'],
      where: 'track_id = ?',
      whereArgs: [trackId],
      orderBy: 'played_at DESC',
      limit: 1,
    );
    if (row.isEmpty) return;
    await db.rawUpdate(
      'UPDATE play_history SET seconds_played = seconds_played + ? WHERE id = ?',
      [seconds, row.first['id']],
    );
  }

  @override
  Future<List<LocalTrack>> recentTracks() async {
    final rows = await (await _db.database).rawQuery(
      'SELECT tracks.* FROM tracks JOIN (SELECT track_id, MAX(played_at) AS latest FROM play_history GROUP BY track_id) recent ON recent.track_id = tracks.id ORDER BY recent.latest DESC',
    );
    return rows.map(LocalTrack.fromMap).toList();
  }

  String _stableHash(String value) {
    var hash = 2166136261;
    for (final unit in value.codeUnits) {
      hash = ((hash ^ unit) * 16777619) & 0xffffffff;
    }
    return hash.toRadixString(16);
  }
}
