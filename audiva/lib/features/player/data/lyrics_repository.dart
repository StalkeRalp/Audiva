import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:sqflite/sqflite.dart';
import '../../library/data/library_database.dart';
import '../../library/domain/local_track.dart';
import '../domain/lyrics_document.dart';

class LyricsRepository {
  LyricsRepository(this._database);
  final LibraryDatabase _database;
  final HttpClient _client = HttpClient()
    ..connectionTimeout = const Duration(seconds: 8);
  static const _translationBase = String.fromEnvironment(
    'AUDIVA_API_BASE_URL',
    defaultValue: 'https://audiva-tau.vercel.app',
  );

  Future<LyricsDocument> load(LocalTrack track, {bool refresh = false}) async {
    final cache = await _cached(track.id);
    if (!refresh && cache != null) return _fromMap(cache);
    if (track.lyrics.trim().isNotEmpty) {
      final embedded = _document(
        synced: track.lyrics,
        plain: track.lyrics,
        source: 'Métadonnées locales',
      );
      await _save(track.id, embedded);
      return embedded;
    }
    if (cache != null && !refresh) return _fromMap(cache);
    if (track.title.trim().isEmpty || track.artist.trim().isEmpty) {
      return const LyricsDocument(
        lines: [],
        plainText: '',
        source: 'Métadonnées insuffisantes',
      );
    }
    try {
      final params = <String, String>{
        'track_name': track.title,
        'artist_name': track.artist,
      };
      if (track.album.isNotEmpty) params['album_name'] = track.album;
      if (track.durationMs > 0) {
        params['duration'] = '${(track.durationMs / 1000).round()}';
      }
      var record = await _request('get', params);
      if (!_hasLyrics(record)) {
        final candidates = await search('${track.artist} ${track.title}');
        record = _bestMatch(candidates, track);
      }
      if (record == null) {
        final missing = const LyricsDocument(
          lines: [],
          plainText: '',
          source: 'LRCLIB',
        );
        await _save(track.id, missing);
        return missing;
      }
      final doc = _document(
        synced: record['syncedLyrics']?.toString() ?? '',
        plain: record['plainLyrics']?.toString() ?? '',
        source: 'LRCLIB',
        instrumental: record['instrumental'] == true,
      );
      await _save(track.id, doc);
      return doc;
    } on SocketException {
      return cache != null
          ? _fromMap(cache)
          : const LyricsDocument(
              lines: [],
              plainText: '',
              source: 'Hors ligne',
              offline: true,
            );
    } on TimeoutException {
      return cache != null
          ? _fromMap(cache)
          : const LyricsDocument(
              lines: [],
              plainText: '',
              source: 'Connexion indisponible',
              offline: true,
            );
    } catch (_) {
      return cache != null
          ? _fromMap(cache)
          : const LyricsDocument(
              lines: [],
              plainText: '',
              source: 'Paroles indisponibles',
            );
    }
  }

  Future<List<LyricsCandidate>> search(String query) async {
    final result = await _request('search', {'q': query});
    if (result is! List) return [];
    return result
        .whereType<Map>()
        .map(
          (item) => LyricsCandidate.fromJson(Map<String, dynamic>.from(item)),
        )
        .where(
          (item) =>
              item.syncedLyrics.isNotEmpty ||
              item.plainLyrics.isNotEmpty ||
              item.instrumental,
        )
        .take(30)
        .toList();
  }

  Future<void> selectCandidate(
    LocalTrack track,
    LyricsCandidate candidate,
  ) async {
    await _save(
      track.id,
      _document(
        synced: candidate.syncedLyrics,
        plain: candidate.plainLyrics,
        source: 'LRCLIB · sélection manuelle',
        instrumental: candidate.instrumental,
      ),
    );
  }

  Future<List<String>> translate(LocalTrack track, LyricsDocument doc) async {
    final current = await _cached(track.id);
    final stored = (current?['translations'] as List?)?.cast<String>();
    if (stored != null && stored.isNotEmpty) return stored;
    final lines = doc.lines.isNotEmpty
        ? doc.lines.map((line) => line.text).toList()
        : doc.plainText.split('\n');
    if (lines.isEmpty || lines.length > 120) {
      throw Exception('Le nombre de lignes à traduire est invalide.');
    }
    final uri = Uri.parse('$_translationBase/api/lyrics/translate');
    final request = await _client
        .postUrl(uri)
        .timeout(const Duration(seconds: 8));
    request.headers.contentType = ContentType.json;
    request.add(utf8.encode(jsonEncode({'lines': lines})));
    final response = await request.close().timeout(const Duration(seconds: 12));
    final body = jsonDecode(await response.transform(utf8.decoder).join());
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception(
        body is Map
            ? (body['error'] ?? 'Traduction indisponible').toString()
            : 'Traduction indisponible',
      );
    }
    final translations = (body['translations'] as List? ?? const [])
        .map((value) => value.toString())
        .toList();
    if (translations.length != lines.length) {
      throw Exception('La traduction retournée ne correspond pas aux paroles.');
    }
    final updated = LyricsDocument(
      lines: doc.lines,
      plainText: doc.plainText,
      source: doc.source,
      translations: translations,
      instrumental: doc.instrumental,
    );
    await _save(track.id, updated);
    return translations;
  }

  Future<dynamic> _request(String endpoint, Map<String, String> params) async {
    final request = await _client
        .getUrl(Uri.https('lrclib.net', '/api/$endpoint', params))
        .timeout(const Duration(seconds: 8));
    request.headers.set('Lrclib-Client', 'Audiva/1.0 (mobile local player)');
    final response = await request.close().timeout(const Duration(seconds: 10));
    final body = await response.transform(utf8.decoder).join();
    if (response.statusCode == 404) return null;
    if (response.statusCode == 429) {
      throw Exception(
        'LRCLIB limite temporairement les requêtes. Réessayez plus tard.',
      );
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw HttpException('Réponse LRCLIB ${response.statusCode}');
    }
    final decoded = jsonDecode(body);
    return decoded is Map ? Map<String, dynamic>.from(decoded) : decoded;
  }

  bool _hasLyrics(Map<String, dynamic>? record) =>
      record != null &&
      (record['instrumental'] == true ||
          (record['syncedLyrics']?.toString().trim().isNotEmpty ?? false) ||
          (record['plainLyrics']?.toString().trim().isNotEmpty ?? false));
  Map<String, dynamic>? _bestMatch(
    List<LyricsCandidate> candidates,
    LocalTrack track,
  ) {
    String norm(String value) => value.toLowerCase().replaceAll(
      RegExp(r'[^\p{L}\p{N}]', unicode: true),
      '',
    );
    final targetTitle = norm(track.title), targetArtist = norm(track.artist);
    final ranked =
        candidates
            .map((candidate) {
              final title = norm(candidate.trackName),
                  artist = norm(candidate.artistName);
              final titleMatches =
                  title == targetTitle ||
                  title.contains(targetTitle) ||
                  targetTitle.contains(title);
              final artistMatches =
                  artist == targetArtist ||
                  artist.contains(targetArtist) ||
                  targetArtist.contains(artist);
              final durationMatches =
                  track.durationMs <= 0 ||
                  candidate.duration <= 0 ||
                  (candidate.duration - track.durationMs / 1000).abs() <= 90;
              return (
                candidate,
                titleMatches && artistMatches && durationMatches
                    ? (title == targetTitle ? 2 : 1) +
                          (artist == targetArtist ? 2 : 1) +
                          (candidate.syncedLyrics.isNotEmpty ? .2 : 0)
                    : -1,
              );
            })
            .where((item) => item.$2 > 0)
            .toList()
          ..sort((a, b) => b.$2.compareTo(a.$2));
    if (ranked.isEmpty) return null;
    final c = ranked.first.$1;
    return {
      'syncedLyrics': c.syncedLyrics,
      'plainLyrics': c.plainLyrics,
      'instrumental': c.instrumental,
    };
  }

  LyricsDocument _document({
    required String synced,
    required String plain,
    required String source,
    bool instrumental = false,
    List<String> translations = const [],
  }) {
    final lines = <LyricLine>[];
    final stamps = RegExp(r'\[(\d+):(\d{2})(?:[.:](\d{1,3}))?\]');
    for (final line in synced.split(RegExp(r'\r?\n'))) {
      final found = stamps.allMatches(line).toList();
      final text = line.replaceAll(RegExp(r'\[[^\]]*\]'), '').trim();
      if (text.isEmpty) continue;
      for (final stamp in found) {
        final millisPart = (stamp.group(3) ?? '')
            .padRight(3, '0')
            .substring(0, 3);
        final ms = int.tryParse(millisPart) ?? 0;
        final seconds =
            (int.tryParse(stamp.group(1)!) ?? 0) * 60 +
            (int.tryParse(stamp.group(2)!) ?? 0);
        lines.add(
          LyricLine(
            at: Duration(seconds: seconds, milliseconds: ms),
            text: text,
          ),
        );
      }
    }
    lines.sort((a, b) => a.at.compareTo(b.at));
    final plainText = plain.trim().isNotEmpty
        ? plain.trim()
        : lines.map((line) => line.text).join('\n');
    return LyricsDocument(
      lines: lines,
      plainText: plainText,
      source: source,
      instrumental: instrumental,
      translations: translations,
    );
  }

  Future<Map<String, dynamic>?> _cached(String id) async {
    final rows = await (await _database.database).query(
      'lyrics_cache',
      where: 'track_id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    try {
      return Map<String, dynamic>.from(
        jsonDecode(rows.first['payload']! as String),
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> _save(String id, LyricsDocument doc) async {
    final payload = {
      'syncedLyrics': doc.lines
          .map(
            (line) =>
                '[${(line.at.inSeconds ~/ 60).toString().padLeft(2, '0')}:${(line.at.inSeconds % 60).toString().padLeft(2, '0')}.${(line.at.inMilliseconds % 1000).toString().padLeft(3, '0')}]${line.text}',
          )
          .join('\n'),
      'plainLyrics': doc.plainText,
      'source': doc.source,
      'instrumental': doc.instrumental,
      'translations': doc.translations,
    };
    await (await _database.database).insert('lyrics_cache', {
      'track_id': id,
      'payload': jsonEncode(payload),
      'fetched_at': DateTime.now().millisecondsSinceEpoch,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  LyricsDocument _fromMap(Map<String, dynamic> map) => _document(
    synced: map['syncedLyrics']?.toString() ?? '',
    plain: map['plainLyrics']?.toString() ?? '',
    source: map['source']?.toString() ?? 'Cache local',
    instrumental: map['instrumental'] == true,
    translations: (map['translations'] as List? ?? const [])
        .map((item) => item.toString())
        .toList(),
  );
  void dispose() => _client.close(force: true);
}
