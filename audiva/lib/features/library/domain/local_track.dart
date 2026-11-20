class LocalTrack {
  const LocalTrack({
    required this.id,
    required this.path,
    required this.title,
    this.artist = '',
    this.album = '',
    this.genre = '',
    this.durationMs = 0,
    this.coverPath,
    this.lyrics = '',
    this.bpm,
    this.musicalKey,
  });
  final String id, path, title, artist, album, genre;
  final int durationMs;
  final String? coverPath;
  final String lyrics;
  final double? bpm;
  final String? musicalKey;
  Map<String, Object?> toMap() => {
    'id': id,
    'path': path,
    'title': title,
    'artist': artist,
    'album': album,
    'genre': genre,
    'duration_ms': durationMs,
    'cover_path': coverPath,
    'lyrics': lyrics,
    'bpm': bpm,
    'musical_key': musicalKey,
  };
  factory LocalTrack.fromMap(Map<String, Object?> map) => LocalTrack(
    id: map['id']! as String,
    path: map['path']! as String,
    title: map['title']! as String,
    artist: map['artist'] as String? ?? '',
    album: map['album'] as String? ?? '',
    genre: map['genre'] as String? ?? '',
    durationMs: map['duration_ms'] as int? ?? 0,
    coverPath: map['cover_path'] as String?,
    lyrics: map['lyrics'] as String? ?? '',
    bpm: (map['bpm'] as num?)?.toDouble(),
    musicalKey: map['musical_key'] as String?,
  );
}
