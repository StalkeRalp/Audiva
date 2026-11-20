class LyricLine {
  const LyricLine({required this.at, required this.text});
  final Duration at;
  final String text;
}

class LyricsDocument {
  const LyricsDocument({
    required this.lines,
    required this.plainText,
    required this.source,
    this.translations = const [],
    this.instrumental = false,
    this.offline = false,
  });
  final List<LyricLine> lines;
  final String plainText;
  final String source;
  final List<String> translations;
  final bool instrumental, offline;
  bool get synchronized => lines.any((line) => line.at > Duration.zero);
  String get displayText =>
      lines.isEmpty ? plainText : lines.map((line) => line.text).join('\n');
}

class LyricsCandidate {
  const LyricsCandidate({
    required this.trackName,
    required this.artistName,
    required this.albumName,
    required this.duration,
    required this.syncedLyrics,
    required this.plainLyrics,
    required this.instrumental,
  });
  final String trackName, artistName, albumName;
  final double duration;
  final String syncedLyrics, plainLyrics;
  final bool instrumental;
  factory LyricsCandidate.fromJson(Map<String, dynamic> json) =>
      LyricsCandidate(
        trackName: (json['trackName'] ?? '').toString(),
        artistName: (json['artistName'] ?? '').toString(),
        albumName: (json['albumName'] ?? '').toString(),
        duration: (json['duration'] as num?)?.toDouble() ?? 0,
        syncedLyrics: (json['syncedLyrics'] ?? '').toString(),
        plainLyrics: (json['plainLyrics'] ?? '').toString(),
        instrumental: json['instrumental'] == true,
      );
}
