import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/theme/audiva_theme.dart';
import '../../../core/widgets/audiva_icon.dart';
import '../../library/data/local_library_repository.dart';
import '../../library/domain/local_track.dart';
import '../../player/application/local_player.dart';
import '../../artist/presentation/artist_screen.dart';

class StatisticsScreen extends StatefulWidget {
  const StatisticsScreen({
    super.key,
    required this.palette,
    required this.repository,
    required this.player,
  });
  final AudivaPalette palette;
  final LocalLibraryRepository repository;
  final LocalPlayer player;
  @override
  State<StatisticsScreen> createState() => _StatisticsScreenState();
}

class _StatisticsScreenState extends State<StatisticsScreen> {
  String _period = 'week';
  int? _selectedHour;
  final _cardKey = GlobalKey();
  late Future<_ListeningRecap> _recap;

  @override
  void initState() {
    super.initState();
    _recap = _load();
  }

  int? get _since {
    final now = DateTime.now();
    final start = switch (_period) {
      'week' => now.subtract(Duration(days: now.weekday - 1)),
      'month' => DateTime(now.year, now.month),
      'year' => DateTime(now.year),
      _ => DateTime(1970),
    };
    return start.millisecondsSinceEpoch;
  }

  Future<_ListeningRecap> _load() async {
    final rows = await widget.repository.listeningEvents(since: _since);
    final tracks = await widget.repository.tracks();
    return _ListeningRecap.from(rows, tracks, _period);
  }

  void _changePeriod(String value) => setState(() {
    _period = value;
    _recap = _load();
  });

  Future<void> _share(_ListeningRecap recap) async {
    try {
      final boundary =
          _cardKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) return;
      final image = await boundary.toImage(pixelRatio: 3);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      if (data == null) throw StateError('Carte indisponible.');
      final bytes = data.buffer.asUint8List();
      await SharePlus.instance.share(
        ShareParams(
          files: [
            XFile.fromData(
              bytes,
              mimeType: 'image/png',
              name: 'audiva-recap.png',
            ),
          ],
          text:
              'Mon récap Audiva ${recap.periodLabel} · ${recap.plays} écoutes · ${recap.topArtist ?? 'ma musique'}',
          title: 'Mon récap Audiva',
        ),
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Impossible de partager le récap : $error')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: widget.palette.background,
    appBar: AppBar(title: const Text('Statistiques & tendances')),
    body: FutureBuilder<_ListeningRecap>(
      future: _recap,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Impossible de calculer les statistiques',
                    style: TextStyle(
                      color: widget.palette.text,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${snapshot.error}',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: widget.palette.muted, fontSize: 11),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: () => setState(() => _recap = _load()),
                    icon: const Icon(Icons.refresh),
                    label: const Text('Réessayer'),
                  ),
                ],
              ),
            ),
          );
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final recap = snapshot.data!;
        return ListView(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 36),
          children: [
            Text(
              'VOTRE MUSIQUE, VOS HABITUDES',
              style: TextStyle(
                color: widget.palette.accent,
                fontSize: 10,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.3,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Votre écoute en clair',
              style: TextStyle(
                color: widget.palette.text,
                fontSize: 28,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 15),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'week', label: Text('Semaine')),
                ButtonSegment(value: 'month', label: Text('Mois')),
                ButtonSegment(value: 'year', label: Text('Année')),
                ButtonSegment(value: 'all', label: Text('Tout')),
              ],
              selected: {_period},
              onSelectionChanged: (value) => _changePeriod(value.first),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: _MetricCard(
                    palette: widget.palette,
                    label: 'Écoutes lancées',
                    value: '${recap.plays}',
                    glyph: AudivaGlyph.play,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _MetricCard(
                    palette: widget.palette,
                    label: 'Temps écouté',
                    value: _formatDuration(recap.seconds),
                    glyph: AudivaGlyph.clock,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _MetricCard(
                    palette: widget.palette,
                    label: 'Artistes',
                    value: '${recap.artistCounts.length}',
                    glyph: AudivaGlyph.profile,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _MetricCard(
                    palette: widget.palette,
                    label: 'Titres distincts',
                    value: '${recap.trackCounts.length}',
                    glyph: AudivaGlyph.album,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            _SectionCard(
              palette: widget.palette,
              title: 'À retenir',
              subtitle: recap.periodLabel,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (recap.topArtist != null)
                    _RankRow(
                      palette: widget.palette,
                      rank: '01',
                      title: recap.topArtist!,
                      subtitle:
                          '${recap.artistCounts[recap.topArtist]} écoutes',
                      onTap: () {
                        final group = recap.tracks
                            .where((track) => track.artist == recap.topArtist)
                            .toList();
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => ArtistScreen(
                              name: recap.topArtist!,
                              tracks: group,
                              palette: widget.palette,
                              player: widget.player,
                            ),
                          ),
                        );
                      },
                    ),
                  if (recap.topTrack != null)
                    _RankRow(
                      palette: widget.palette,
                      rank: '♪',
                      title: recap.topTrack!.title,
                      subtitle:
                          '${recap.topTrack!.artist} · ${recap.trackCounts[recap.topTrack!.id]} lectures',
                      onTap: () => widget.player.playTrack(
                        recap.topTrack!,
                        recap.tracks,
                      ),
                    ),
                  if (recap.genres.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      'Styles les plus présents',
                      style: TextStyle(
                        color: widget.palette.muted,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    ...recap.genres.entries
                        .take(4)
                        .map(
                          (entry) => _BarRow(
                            palette: widget.palette,
                            label: entry.key,
                            value: entry.value,
                            max: recap.genres.values.first,
                          ),
                        ),
                  ],
                  if (recap.plays == 0)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        'Lancez quelques titres pour voir apparaître vos tendances personnelles.',
                        style: TextStyle(
                          color: widget.palette.muted,
                          fontSize: 12,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            _SectionCard(
              palette: widget.palette,
              title: 'À chaque heure, votre bande-son',
              subtitle: 'Répartition de vos lancements selon l’heure locale',
              child: Column(
                children: [
                  SizedBox(
                    height: 210,
                    child: LayoutBuilder(
                      builder: (context, constraints) => GestureDetector(
                        onTapDown: (details) {
                          final local = details.localPosition;
                          final dx = local.dx - constraints.maxWidth / 2,
                              dy = local.dy - 105;
                          final angle =
                              (math.atan2(dy, dx) + math.pi / 2 + math.pi * 2) %
                              (math.pi * 2);
                          setState(
                            () => _selectedHour = (angle / (math.pi * 2) * 24)
                                .floor()
                                .clamp(0, 23),
                          );
                        },
                        child: CustomPaint(
                          painter: _HourRingPainter(
                            recap.hours,
                            widget.palette,
                            _selectedHour,
                          ),
                          child: Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  _selectedHour == null
                                      ? '24 h'
                                      : '${_selectedHour!.toString().padLeft(2, '0')} h',
                                  style: TextStyle(
                                    color: widget.palette.text,
                                    fontSize: 23,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                Text(
                                  _selectedHour == null
                                      ? 'toute la journée'
                                      : '${recap.hours[_selectedHour!]} écoutes',
                                  style: TextStyle(
                                    color: widget.palette.muted,
                                    fontSize: 10,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  Text(
                    recap.topHour == null
                        ? 'Aucune heure dominante pour l’instant.'
                        : 'Votre heure la plus musicale : ${recap.topHour!.toString().padLeft(2, '0')} h',
                    style: TextStyle(color: widget.palette.muted, fontSize: 11),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            RepaintBoundary(
              key: _cardKey,
              child: _ShareCard(recap: recap, palette: widget.palette),
            ),
            const SizedBox(height: 10),
            FilledButton.icon(
              onPressed: recap.plays == 0 ? null : () => _share(recap),
              icon: const Icon(CupertinoIcons.share),
              label: const Text('Partager mon récap'),
            ),
            const SizedBox(height: 10),
            Text(
              'Les statistiques sont calculées sur cet appareil à partir des lancements et durées enregistrés par Audiva.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: widget.palette.muted,
                fontSize: 10,
                height: 1.45,
              ),
            ),
          ],
        );
      },
    ),
  );
}

class _ListeningRecap {
  _ListeningRecap(
    this.plays,
    this.seconds,
    this.tracks,
    this.artistCounts,
    this.trackCounts,
    this.genres,
    this.hours,
    this.period,
  );
  final int plays, seconds;
  final List<LocalTrack> tracks;
  final Map<String, int> artistCounts, trackCounts, genres;
  final List<int> hours;
  final String period;
  String get periodLabel => switch (period) {
    'week' => 'Cette semaine',
    'month' => 'Ce mois-ci',
    'year' => 'Cette année',
    _ => 'Depuis le début',
  };
  String? get topArtist =>
      artistCounts.isEmpty ? null : artistCounts.keys.first;
  LocalTrack? get topTrack {
    if (trackCounts.isEmpty) return null;
    final id = trackCounts.keys.first;
    for (final track in tracks) {
      if (track.id == id) return track;
    }
    return null;
  }

  int? get topHour => hours.every((value) => value == 0)
      ? null
      : hours.indexOf(hours.reduce((a, b) => a > b ? a : b));
  factory _ListeningRecap.from(
    List<Map<String, Object?>> rows,
    List<LocalTrack> tracks,
    String period,
  ) {
    final artists = <String, int>{},
        ids = <String, int>{},
        genres = <String, int>{};
    var seconds = 0;
    final hours = List<int>.filled(24, 0);
    for (final row in rows) {
      final artist = (row['artist'] as String? ?? '').trim();
      final id = row['track_id'] as String? ?? '';
      final genre = (row['genre'] as String? ?? '').split(',').first.trim();
      if (artist.isNotEmpty) {
        artists.update(artist, (n) => n + 1, ifAbsent: () => 1);
      }
      if (id.isNotEmpty) ids.update(id, (n) => n + 1, ifAbsent: () => 1);
      if (genre.isNotEmpty) {
        genres.update(genre, (n) => n + 1, ifAbsent: () => 1);
      }
      seconds += (row['seconds_played'] as int? ?? 0);
      final timestamp = row['played_at'] as int?;
      if (timestamp != null) {
        hours[DateTime.fromMillisecondsSinceEpoch(timestamp).hour]++;
      }
    }
    return _ListeningRecap(
      rows.length,
      seconds,
      tracks,
      Map.fromEntries(
        artists.entries.toList()..sort((a, b) => b.value.compareTo(a.value)),
      ),
      Map.fromEntries(
        ids.entries.toList()..sort((a, b) => b.value.compareTo(a.value)),
      ),
      Map.fromEntries(
        genres.entries.toList()..sort((a, b) => b.value.compareTo(a.value)),
      ),
      hours,
      period,
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.palette,
    required this.label,
    required this.value,
    required this.glyph,
  });
  final AudivaPalette palette;
  final String label, value;
  final AudivaGlyph glyph;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(15),
    decoration: BoxDecoration(
      color: palette.surface,
      borderRadius: BorderRadius.circular(17),
      border: Border.all(color: palette.border),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AudivaIcon(glyph, color: palette.accent, size: 20),
        const SizedBox(height: 10),
        Text(
          value,
          style: TextStyle(
            color: palette.text,
            fontSize: 22,
            fontWeight: FontWeight.w800,
          ),
        ),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(color: palette.muted, fontSize: 10),
        ),
      ],
    ),
  );
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.palette,
    required this.title,
    required this.subtitle,
    required this.child,
  });
  final AudivaPalette palette;
  final String title, subtitle;
  final Widget child;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: palette.surface,
      borderRadius: BorderRadius.circular(19),
      border: Border.all(color: palette.border),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            color: palette.text,
            fontSize: 17,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 3),
        Text(subtitle, style: TextStyle(color: palette.muted, fontSize: 10)),
        const SizedBox(height: 13),
        child,
      ],
    ),
  );
}

class _RankRow extends StatelessWidget {
  const _RankRow({
    required this.palette,
    required this.rank,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });
  final AudivaPalette palette;
  final String rank, title, subtitle;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: EdgeInsets.zero,
    leading: Text(
      rank,
      style: TextStyle(color: palette.accent, fontWeight: FontWeight.w800),
    ),
    title: Text(
      title,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        color: palette.text,
        fontSize: 13,
        fontWeight: FontWeight.w700,
      ),
    ),
    subtitle: Text(
      subtitle,
      style: TextStyle(color: palette.muted, fontSize: 10),
    ),
    trailing: Icon(
      CupertinoIcons.chevron_right,
      color: palette.muted,
      size: 15,
    ),
    onTap: onTap,
  );
}

class _BarRow extends StatelessWidget {
  const _BarRow({
    required this.palette,
    required this.label,
    required this.value,
    required this.max,
  });
  final AudivaPalette palette;
  final String label;
  final int value, max;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 7),
    child: Row(
      children: [
        SizedBox(
          width: 86,
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: palette.text, fontSize: 10),
          ),
        ),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(9),
            child: LinearProgressIndicator(
              value: max == 0 ? 0 : value / max,
              minHeight: 7,
              backgroundColor: palette.raised,
              color: palette.accent,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Text('$value', style: TextStyle(color: palette.muted, fontSize: 10)),
      ],
    ),
  );
}

class _ShareCard extends StatelessWidget {
  const _ShareCard({required this.recap, required this.palette});
  final _ListeningRecap recap;
  final AudivaPalette palette;
  @override
  Widget build(BuildContext context) => AspectRatio(
    aspectRatio: 9 / 16,
    child: Container(
      padding: const EdgeInsets.all(25),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: palette.apple
              ? [const Color(0xffeff8f7), const Color(0xffdcefed), Colors.white]
              : [
                  const Color(0xff10102b),
                  const Color(0xff183d5b),
                  const Color(0xff07111f),
                ],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Spacer(),
          Text(
            'AUDIVA  ·  ${recap.periodLabel.toUpperCase()}',
            style: TextStyle(
              color: palette.accent,
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.4,
            ),
          ),
          const SizedBox(height: 15),
          Text(
            'Votre musique.\nVotre empreinte.',
            style: TextStyle(
              color: palette.text,
              fontSize: 31,
              height: 1.08,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 27),
          _shareStat('ÉCOUTES', '${recap.plays}'),
          _shareStat('TEMPS D’ÉCOUTE', _formatDuration(recap.seconds)),
          _shareStat(
            'ARTISTE LE PLUS ÉCOUTÉ',
            recap.topArtist ?? 'À découvrir',
          ),
          _shareStat(
            'TITRE DU MOMENT',
            recap.topTrack?.title ?? 'Votre prochain favori',
          ),
          const Spacer(),
          Row(
            children: [
              Icon(CupertinoIcons.waveform, color: palette.accent),
              const SizedBox(width: 8),
              Text(
                'Audiva',
                style: TextStyle(
                  color: palette.text,
                  fontWeight: FontWeight.w800,
                  fontSize: 17,
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  );
  Widget _shareStat(String label, String value) => Padding(
    padding: const EdgeInsets.only(bottom: 18),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            color: palette.muted,
            fontSize: 9,
            fontWeight: FontWeight.w800,
            letterSpacing: 1,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: palette.text,
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    ),
  );
}

String _formatDuration(int seconds) {
  final hours = seconds ~/ 3600, minutes = (seconds % 3600) ~/ 60;
  return hours > 0 ? '${hours}h $minutes m' : '$minutes min';
}

class _HourRingPainter extends CustomPainter {
  _HourRingPainter(this.values, this.palette, this.selected);
  final List<int> values;
  final AudivaPalette palette;
  final int? selected;
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) * .39;
    final maxValue = values.fold<int>(0, (a, b) => a > b ? a : b);
    for (var i = 0; i < 24; i++) {
      final start = -math.pi / 2 + i * math.pi * 2 / 24 + .018;
      final fraction = maxValue == 0 ? .08 : (.08 + .92 * values[i] / maxValue);
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = selected == i ? 13 : 9
        ..color = selected == null || selected == i
            ? palette.accent
            : palette.accent.withValues(alpha: .22 + .42 * fraction);
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        start,
        math.pi * 2 / 24 - .04,
        false,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _HourRingPainter oldDelegate) =>
      oldDelegate.values != values ||
      oldDelegate.selected != selected ||
      oldDelegate.palette != palette;
}
