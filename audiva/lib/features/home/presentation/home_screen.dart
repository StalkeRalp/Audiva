import 'dart:io';
import 'package:flutter/material.dart';
import '../../../core/theme/audiva_theme.dart';
import '../../../core/widgets/audiva_backdrop_carousel.dart';
import '../../../core/widgets/audiva_icon.dart';
import '../../library/application/library_controller.dart';
import '../../library/domain/local_track.dart';
import '../../player/application/local_player.dart';

const _homeBannerSlides = <AudivaBackdropSlide>[
  AudivaBackdropSlide.video('assets/videos/videos1.mp4'),
  AudivaBackdropSlide.video('assets/videos/videos2.mp4'),
  AudivaBackdropSlide.video('assets/videos/5ieme.mp4'),
  AudivaBackdropSlide.image(
    'assets/images/banners/pexels-cottonbro-5077407.jpg',
  ),
  AudivaBackdropSlide.image(
    'assets/images/banners/pexels-egorkomarov-126054167.jpg',
  ),
  AudivaBackdropSlide.image(
    'assets/images/banners/pexels-sound-on-3756747.jpg',
  ),
];

class HomeScreen extends StatelessWidget {
  const HomeScreen({
    super.key,
    required this.palette,
    required this.library,
    required this.player,
    required this.onArtist,
    required this.onSearch,
    required this.onLibrary,
    required this.active,
  });

  final AudivaPalette palette;
  final LibraryController library;
  final LocalPlayer player;
  final void Function(String, List<LocalTrack>) onArtist;
  final VoidCallback onSearch;
  final VoidCallback onLibrary;
  final bool active;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: library,
    builder: (context, _) {
      final tracks = library.tracks;
      final artists = _unique(tracks.map((track) => track.artist));
      final albums = _unique(tracks.map((track) => track.album));
      final genres = _unique(tracks.expand((track) => track.genre.split(',')));
      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 30),
        children: [
          _homeHero(context),
          const SizedBox(height: 14),
          _searchBar(context),
          const SizedBox(height: 25),
          _sectionHeader('Ajouts récents', '${tracks.length} titres', palette),
          const SizedBox(height: 12),
          if (tracks.isEmpty)
            _emptyPanel(
              icon: AudivaGlyph.music,
              title: 'Votre musique prend place ici',
              description:
                  'Importez des titres pour créer votre univers et les retrouver hors ligne.',
              action: 'Ouvrir ma bibliothèque',
              onTap: onLibrary,
              palette: palette,
            )
          else
            SizedBox(
              height: 206,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: tracks.length > 10 ? 10 : tracks.length,
                separatorBuilder: (_, _) => const SizedBox(width: 12),
                itemBuilder: (_, index) => _TrackCard(
                  track: tracks[index],
                  palette: palette,
                  onTap: () => player.playTrack(tracks[index], tracks),
                ),
              ),
            ),
          if (artists.isNotEmpty) ...[
            const SizedBox(height: 25),
            _sectionHeader(
              'Vos artistes',
              '${artists.length} artistes',
              palette,
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 116,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: artists.length > 12 ? 12 : artists.length,
                separatorBuilder: (_, _) => const SizedBox(width: 12),
                itemBuilder: (_, index) => _ArtistCard(
                  name: artists[index],
                  track: tracks.firstWhere(
                    (track) => track.artist.trim() == artists[index],
                  ),
                  palette: palette,
                  onTap: () => onArtist(
                    artists[index],
                    tracks
                        .where((track) => track.artist.trim() == artists[index])
                        .toList(),
                  ),
                ),
              ),
            ),
          ],
          if (albums.isNotEmpty) ...[
            const SizedBox(height: 25),
            _sectionHeader(
              'Albums de votre collection',
              '${albums.length} albums',
              palette,
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 196,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: albums.length > 10 ? 10 : albums.length,
                separatorBuilder: (_, _) => const SizedBox(width: 12),
                itemBuilder: (_, index) {
                  final albumTracks = tracks
                      .where((track) => track.album.trim() == albums[index])
                      .toList();
                  return _TrackCard(
                    track: albumTracks.first,
                    titleOverride: albums[index],
                    subtitleOverride: albumTracks.first.artist,
                    palette: palette,
                    onTap: () =>
                        player.playTrack(albumTracks.first, albumTracks),
                  );
                },
              ),
            ),
          ],
          if (genres.isNotEmpty) ...[
            const SizedBox(height: 26),
            _sectionHeader('Vos genres', 'À partir de vos fichiers', palette),
            const SizedBox(height: 12),
            Wrap(
              spacing: 9,
              runSpacing: 9,
              children: genres
                  .take(12)
                  .map((genre) => _GenreChip(genre: genre, palette: palette))
                  .toList(),
            ),
          ],
          const SizedBox(height: 25),
          _localFeature(palette, tracks.length, library.playlists.length),
        ],
      );
    },
  );

  Widget _homeHero(BuildContext context) => SizedBox(
    height: 350,
    child: ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: Stack(
        fit: StackFit.expand,
        children: [
          AudivaBackdropCarousel(
            slides: _homeBannerSlides,
            active: active,
            interval: const Duration(seconds: 6),
            photoOnlyIndicators: true,
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(21, 24, 20, 34),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Text(
                  'AUDIVA  /  VOTRE MUSIQUE',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: .78),
                    fontSize: 10,
                    letterSpacing: 1.8,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Laissez le son\ndonner le ton.',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 34,
                    height: 1.04,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -.8,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Vos titres, vos découvertes, à votre rythme.',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: .85),
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 17),
                Row(
                  children: [
                    FilledButton.icon(
                      onPressed: onLibrary,
                      icon: const Icon(Icons.library_music_rounded, size: 18),
                      label: const Text('Ma bibliothèque'),
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xff76eee9),
                        foregroundColor: const Color(0xff06101f),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 15,
                          vertical: 12,
                        ),
                      ),
                    ),
                    const SizedBox(width: 9),
                    IconButton.filledTonal(
                      onPressed: onSearch,
                      tooltip: 'Rechercher un titre',
                      style: IconButton.styleFrom(
                        backgroundColor: Colors.white.withValues(alpha: .16),
                        foregroundColor: Colors.white,
                      ),
                      icon: const Icon(Icons.search_rounded),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );

  Widget _searchBar(BuildContext context) => Material(
    color: palette.surface.withValues(alpha: palette.apple ? .74 : .68),
    borderRadius: BorderRadius.circular(18),
    child: InkWell(
      onTap: onSearch,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        height: 54,
        padding: const EdgeInsets.symmetric(horizontal: 15),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: palette.border),
        ),
        child: Row(
          children: [
            AudivaIcon(AudivaGlyph.search, color: palette.muted),
            const SizedBox(width: 11),
            Text(
              'Rechercher titres, artistes, albums',
              style: TextStyle(color: palette.muted, fontSize: 13),
            ),
            const Spacer(),
            Icon(Icons.graphic_eq_rounded, color: palette.accent, size: 20),
          ],
        ),
      ),
    ),
  );

  Widget _localFeature(
    AudivaPalette p,
    int trackCount,
    int playlistCount,
  ) => Container(
    padding: const EdgeInsets.all(17),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: p.border),
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          p.accent.withValues(alpha: .17),
          p.secondary.withValues(alpha: .11),
          p.surface,
        ],
      ),
    ),
    child: Row(
      children: [
        Container(
          width: 46,
          height: 46,
          decoration: BoxDecoration(
            color: p.accent.withValues(alpha: .15),
            borderRadius: BorderRadius.circular(14),
          ),
          child: AudivaIcon(AudivaGlyph.sparkles, color: p.accent),
        ),
        const SizedBox(width: 13),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Votre univers Audiva',
                style: TextStyle(
                  color: p.text,
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '$trackCount titres · $playlistCount playlists disponibles hors ligne',
                style: TextStyle(color: p.muted, fontSize: 11),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _emptyPanel({
    required AudivaGlyph icon,
    required String title,
    required String description,
    required String action,
    required VoidCallback onTap,
    required AudivaPalette palette,
  }) => Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: palette.surface,
      borderRadius: BorderRadius.circular(19),
      border: Border.all(color: palette.border),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AudivaIcon(icon, size: 24, color: palette.accent),
        const SizedBox(height: 10),
        Text(
          title,
          style: TextStyle(color: palette.text, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 5),
        Text(description, style: TextStyle(color: palette.muted, fontSize: 12)),
        const SizedBox(height: 11),
        TextButton(onPressed: onTap, child: Text(action)),
      ],
    ),
  );

  static Widget _sectionHeader(
    String title,
    String subtitle,
    AudivaPalette p,
  ) => Row(
    children: [
      Expanded(
        child: Text(
          title,
          style: TextStyle(
            color: p.text,
            fontSize: 18,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
      Text(subtitle, style: TextStyle(color: p.muted, fontSize: 10)),
    ],
  );

  static List<String> _unique(Iterable<String> input) => input
      .map((value) => value.trim())
      .where((value) => value.isNotEmpty)
      .toSet()
      .toList();
}

class _TrackCard extends StatelessWidget {
  const _TrackCard({
    required this.track,
    required this.palette,
    required this.onTap,
    this.titleOverride,
    this.subtitleOverride,
  });
  final LocalTrack track;
  final AudivaPalette palette;
  final VoidCallback onTap;
  final String? titleOverride, subtitleOverride;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 146,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(17),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(15),
            child: SizedBox(
              width: 146,
              height: 146,
              child:
                  track.coverPath != null && File(track.coverPath!).existsSync()
                  ? Image.file(File(track.coverPath!), fit: BoxFit.cover)
                  : ColoredBox(
                      color: palette.raised,
                      child: Center(
                        child: AudivaIcon(
                          AudivaGlyph.album,
                          size: 34,
                          color: palette.accent,
                        ),
                      ),
                    ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            titleOverride ?? track.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: palette.text,
              fontWeight: FontWeight.w700,
              fontSize: 12,
            ),
          ),
          Text(
            subtitleOverride ??
                (track.artist.isEmpty ? 'Fichier local' : track.artist),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: palette.muted, fontSize: 10),
          ),
        ],
      ),
    ),
  );
}

class _ArtistCard extends StatelessWidget {
  const _ArtistCard({
    required this.name,
    required this.track,
    required this.palette,
    required this.onTap,
  });
  final String name;
  final LocalTrack track;
  final AudivaPalette palette;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => SizedBox(
    width: 82,
    child: InkWell(
      onTap: onTap,
      child: Column(
        children: [
          ClipOval(
            child: SizedBox(
              width: 70,
              height: 70,
              child:
                  track.coverPath != null && File(track.coverPath!).existsSync()
                  ? Image.file(File(track.coverPath!), fit: BoxFit.cover)
                  : ColoredBox(
                      color: palette.raised,
                      child: Center(
                        child: AudivaIcon(
                          AudivaGlyph.profile,
                          color: palette.accent,
                        ),
                      ),
                    ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: palette.text,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    ),
  );
}

class _GenreChip extends StatelessWidget {
  const _GenreChip({required this.genre, required this.palette});
  final String genre;
  final AudivaPalette palette;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
    decoration: BoxDecoration(
      color: palette.raised,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: palette.border),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        AudivaIcon(AudivaGlyph.music, size: 15, color: palette.accent),
        const SizedBox(width: 7),
        Text(
          genre,
          style: TextStyle(
            color: palette.text,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    ),
  );
}
