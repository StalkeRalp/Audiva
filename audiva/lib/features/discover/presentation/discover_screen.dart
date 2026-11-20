import 'dart:io';
import 'package:flutter/material.dart';
import '../../../core/theme/audiva_theme.dart';
import '../../../core/widgets/audiva_backdrop_carousel.dart';
import '../../../core/widgets/audiva_icon.dart';
import '../../library/application/library_controller.dart';
import '../../library/domain/local_track.dart';
import '../../player/application/local_player.dart';

const _discoverSlides = <AudivaBackdropSlide>[
  AudivaBackdropSlide.image('assets/images/hero-decouverte.jpg'),
  AudivaBackdropSlide.image(
    'assets/images/banners/pexels-imudruk-11114670.jpg',
  ),
  AudivaBackdropSlide.image('assets/images/hero-tendances.jpg'),
  AudivaBackdropSlide.video('assets/videos/5ieme.mp4'),
  AudivaBackdropSlide.image(
    'assets/images/banners/pexels-egorkomarov-12605416.jpg',
  ),
  AudivaBackdropSlide.image('assets/images/hero-recommandation.jpg'),
  AudivaBackdropSlide.image('assets/images/banners/2.jpg'),
  AudivaBackdropSlide.video('assets/videos/videos2.mp4'),
  AudivaBackdropSlide.image('assets/images/hero-playlist.jpg'),
];

class DiscoverScreen extends StatefulWidget {
  const DiscoverScreen({
    super.key,
    required this.palette,
    required this.library,
    required this.player,
    required this.onArtist,
    required this.onGenre,
    required this.onLibrary,
    required this.active,
  });
  final AudivaPalette palette;
  final LibraryController library;
  final LocalPlayer player;
  final void Function(String, List<LocalTrack>) onArtist;
  final ValueChanged<String> onGenre;
  final VoidCallback onLibrary;
  final bool active;

  @override
  State<DiscoverScreen> createState() => _DiscoverScreenState();
}

class _DiscoverScreenState extends State<DiscoverScreen> {
  String? _selectedGenre;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: widget.library,
    builder: (context, _) {
      final tracks = widget.library.tracks;
      final genres = _genres(tracks);
      final albums = tracks
          .where((track) => track.album.trim().isNotEmpty)
          .map((track) => track.album.trim())
          .toSet()
          .toList();
      final selectedTracks = _selectedGenre == null
          ? tracks
          : tracks
                .where(
                  (track) => track.genre.toLowerCase().contains(
                    _selectedGenre!.toLowerCase(),
                  ),
                )
                .toList();
      final artists = tracks
          .map((track) => track.artist.trim())
          .where((artist) => artist.isNotEmpty)
          .toSet()
          .toList();
      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 30),
        children: [
          _hero(context, tracks),
          const SizedBox(height: 25),
          _heading(
            'Découvrir par genre',
            'Vos styles, tirés des tags de votre musique',
            widget.palette,
          ),
          const SizedBox(height: 12),
          if (genres.isEmpty)
            _emptyGenres()
          else
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: genres.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                mainAxisExtent: 72,
              ),
              itemBuilder: (context, index) => _GenreTile(
                genre: genres[index],
                count: tracks
                    .where(
                      (track) => track.genre.toLowerCase().contains(
                        genres[index].toLowerCase(),
                      ),
                    )
                    .length,
                palette: widget.palette,
                selected: _selectedGenre == genres[index],
                onTap: () => setState(
                  () => _selectedGenre = _selectedGenre == genres[index]
                      ? null
                      : genres[index],
                ),
                index: index,
              ),
            ),
          const SizedBox(height: 25),
          _heading(
            _selectedGenre ?? 'Vos titres du moment',
            _selectedGenre == null
                ? 'À retrouver dans votre collection'
                : '${selectedTracks.length} titres de ce genre',
            widget.palette,
            action: _selectedGenre == null ? null : 'Tout voir',
            onAction: _selectedGenre == null
                ? null
                : () => widget.onGenre(_selectedGenre!),
          ),
          const SizedBox(height: 11),
          if (selectedTracks.isEmpty)
            _noLocalTracks()
          else
            ...selectedTracks
                .take(6)
                .map(
                  (track) => _DiscoveryTrackRow(
                    track: track,
                    palette: widget.palette,
                    onTap: () => widget.player.playTrack(track, selectedTracks),
                  ),
                ),
          if (artists.isNotEmpty) ...[
            const SizedBox(height: 24),
            _heading(
              'Artistes de votre collection',
              '${artists.length} artistes',
              widget.palette,
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 133,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: artists.length > 12 ? 12 : artists.length,
                separatorBuilder: (_, _) => const SizedBox(width: 12),
                itemBuilder: (_, index) {
                  final name = artists[index];
                  final artistTracks = tracks
                      .where((track) => track.artist.trim() == name)
                      .toList();
                  return _ArtistTile(
                    name: name,
                    track: artistTracks.first,
                    palette: widget.palette,
                    onTap: () => widget.onArtist(name, artistTracks),
                  );
                },
              ),
            ),
          ],
          if (albums.isNotEmpty) ...[
            const SizedBox(height: 24),
            _heading(
              'Albums de votre collection',
              '${albums.length} albums',
              widget.palette,
            ),
            const SizedBox(height: 11),
            SizedBox(
              height: 190,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: albums.length > 10 ? 10 : albums.length,
                separatorBuilder: (_, _) => const SizedBox(width: 11),
                itemBuilder: (_, index) {
                  final albumTracks = tracks
                      .where((track) => track.album.trim() == albums[index])
                      .toList();
                  return _AlbumTile(
                    album: albums[index],
                    track: albumTracks.first,
                    palette: widget.palette,
                    onTap: () =>
                        widget.player.playTrack(albumTracks.first, albumTracks),
                  );
                },
              ),
            ),
          ],
          if (widget.library.playlists.isNotEmpty) ...[
            const SizedBox(height: 24),
            _heading(
              'Playlists hors ligne',
              '${widget.library.playlists.length} playlists',
              widget.palette,
            ),
            const SizedBox(height: 8),
            ...widget.library.playlists
                .take(5)
                .map(
                  (name) => ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                    leading: Container(
                      width: 43,
                      height: 43,
                      decoration: BoxDecoration(
                        color: widget.palette.accent.withValues(alpha: .13),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: AudivaIcon(
                        AudivaGlyph.album,
                        color: widget.palette.accent,
                      ),
                    ),
                    title: Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: widget.palette.text,
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                    ),
                    subtitle: Text(
                      'Playlist enregistrée sur cet appareil',
                      style: TextStyle(
                        color: widget.palette.muted,
                        fontSize: 10,
                      ),
                    ),
                    trailing: Icon(
                      Icons.play_arrow_rounded,
                      color: widget.palette.accent,
                    ),
                    onTap: () async {
                      final playlistTracks = await widget.library.repository
                          .playlistTracks(name);
                      if (playlistTracks.isNotEmpty) {
                        widget.player.playTrack(
                          playlistTracks.first,
                          playlistTracks,
                        );
                      }
                    },
                  ),
                ),
          ],
          const SizedBox(height: 23),
          _collectionCard(context, tracks),
        ],
      );
    },
  );

  Widget _hero(BuildContext context, List<LocalTrack> tracks) => SizedBox(
    height: 350,
    child: ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: Stack(
        fit: StackFit.expand,
        children: [
          AudivaBackdropCarousel(
            slides: _discoverSlides,
            active: widget.active,
            interval: const Duration(seconds: 8),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(21, 25, 20, 27),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Text(
                  'AUDIVA  /  DÉCOUVERTE',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: .78),
                    fontSize: 10,
                    letterSpacing: 1.8,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 9),
                const Text(
                  'Trouvez votre\nprochaine vibration.',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 31,
                    height: 1.03,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -.7,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  tracks.isEmpty
                      ? 'Explorez votre musique, même hors ligne.'
                      : '${tracks.length} titres disponibles dans votre bibliothèque.',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: .85),
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 15),
                FilledButton.icon(
                  onPressed: tracks.isEmpty
                      ? widget.onLibrary
                      : () => widget.player.playTrack(tracks.first, tracks),
                  icon: Icon(
                    tracks.isEmpty
                        ? Icons.library_music_rounded
                        : Icons.play_arrow_rounded,
                    size: 19,
                  ),
                  label: Text(
                    tracks.isEmpty
                        ? 'Ajouter ma musique'
                        : 'Écouter ma sélection',
                  ),
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xff76eee9),
                    foregroundColor: const Color(0xff06101f),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 15,
                      vertical: 12,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );

  Widget _emptyGenres() => Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: widget.palette.surface,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: widget.palette.border),
    ),
    child: Row(
      children: [
        AudivaIcon(AudivaGlyph.discover, color: widget.palette.accent),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            'Les genres apparaîtront ici à partir des tags de vos fichiers musicaux.',
            style: TextStyle(color: widget.palette.muted, fontSize: 12),
          ),
        ),
        TextButton(onPressed: widget.onLibrary, child: const Text('Importer')),
      ],
    ),
  );

  Widget _noLocalTracks() => Container(
    padding: const EdgeInsets.all(17),
    decoration: BoxDecoration(
      color: widget.palette.surface,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: widget.palette.border),
    ),
    child: Row(
      children: [
        Icon(Icons.headphones_rounded, color: widget.palette.accent),
        const SizedBox(width: 11),
        Expanded(
          child: Text(
            'Importez des titres pour découvrir votre collection par style.',
            style: TextStyle(color: widget.palette.muted, fontSize: 12),
          ),
        ),
        TextButton(onPressed: widget.onLibrary, child: const Text('Importer')),
      ],
    ),
  );

  Widget _collectionCard(
    BuildContext context,
    List<LocalTrack> tracks,
  ) => Container(
    padding: const EdgeInsets.all(17),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: widget.palette.border),
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          widget.palette.secondary.withValues(alpha: .17),
          widget.palette.accent.withValues(alpha: .11),
          widget.palette.surface,
        ],
      ),
    ),
    child: Row(
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: widget.palette.accent.withValues(alpha: .16),
            borderRadius: BorderRadius.circular(13),
          ),
          child: AudivaIcon(AudivaGlyph.sparkles, color: widget.palette.accent),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Votre univers vous attend',
                style: TextStyle(
                  color: widget.palette.text,
                  fontWeight: FontWeight.w800,
                  fontSize: 14,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '${tracks.length} titres · ${widget.library.playlists.length} playlists, conservés sur cet appareil',
                style: TextStyle(color: widget.palette.muted, fontSize: 10),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  static List<String> _genres(List<LocalTrack> tracks) => tracks
      .expand((track) => track.genre.split(','))
      .map((value) => value.trim())
      .where((value) => value.isNotEmpty)
      .toSet()
      .toList();

  static Widget _heading(
    String title,
    String subtitle,
    AudivaPalette palette, {
    String? action,
    VoidCallback? onAction,
  }) => Row(
    children: [
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: TextStyle(
                color: palette.text,
                fontSize: 18,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              subtitle,
              style: TextStyle(color: palette.muted, fontSize: 10),
            ),
          ],
        ),
      ),
      if (action != null) TextButton(onPressed: onAction, child: Text(action)),
    ],
  );
}

class _GenreTile extends StatelessWidget {
  const _GenreTile({
    required this.genre,
    required this.count,
    required this.palette,
    required this.selected,
    required this.onTap,
    required this.index,
  });
  final String genre;
  final int count;
  final AudivaPalette palette;
  final bool selected;
  final VoidCallback onTap;
  final int index;
  static const _colors = [
    Color(0xff155e64),
    Color(0xff42528c),
    Color(0xff795443),
    Color(0xff455d49),
    Color(0xff644b7d),
    Color(0xff346b72),
  ];
  @override
  Widget build(BuildContext context) => Material(
    color: Colors.transparent,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(15),
      child: Ink(
        decoration: BoxDecoration(
          color: selected
              ? palette.accent.withValues(alpha: .25)
              : _colors[index % _colors.length].withValues(
                  alpha: palette.apple ? .86 : .72,
                ),
          borderRadius: BorderRadius.circular(15),
          border: Border.all(color: selected ? palette.accent : palette.border),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      genre,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '$count titre${count == 1 ? '' : 's'}',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: .78),
                        fontSize: 10,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.graphic_eq_rounded,
                color: Colors.white,
                size: 22,
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _DiscoveryTrackRow extends StatelessWidget {
  const _DiscoveryTrackRow({
    required this.track,
    required this.palette,
    required this.onTap,
  });
  final LocalTrack track;
  final AudivaPalette palette;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: const EdgeInsets.symmetric(horizontal: 3, vertical: 2),
    onTap: onTap,
    leading: ClipRRect(
      borderRadius: BorderRadius.circular(9),
      child: SizedBox(
        width: 47,
        height: 47,
        child: track.coverPath != null && File(track.coverPath!).existsSync()
            ? Image.file(File(track.coverPath!), fit: BoxFit.cover)
            : ColoredBox(
                color: palette.raised,
                child: Center(
                  child: AudivaIcon(
                    AudivaGlyph.album,
                    size: 21,
                    color: palette.accent,
                  ),
                ),
              ),
      ),
    ),
    title: Text(
      track.title,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        color: palette.text,
        fontWeight: FontWeight.w700,
        fontSize: 12,
      ),
    ),
    subtitle: Text(
      track.artist.isEmpty ? 'Fichier local' : track.artist,
      maxLines: 1,
      style: TextStyle(color: palette.muted, fontSize: 10),
    ),
    trailing: Icon(Icons.play_circle_outline_rounded, color: palette.accent),
  );
}

class _ArtistTile extends StatelessWidget {
  const _ArtistTile({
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

class _AlbumTile extends StatelessWidget {
  const _AlbumTile({
    required this.album,
    required this.track,
    required this.palette,
    required this.onTap,
  });
  final String album;
  final LocalTrack track;
  final AudivaPalette palette;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => SizedBox(
    width: 145,
    child: InkWell(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: SizedBox(
              width: 145,
              height: 145,
              child:
                  track.coverPath != null && File(track.coverPath!).existsSync()
                  ? Image.file(File(track.coverPath!), fit: BoxFit.cover)
                  : ColoredBox(
                      color: palette.raised,
                      child: Center(
                        child: AudivaIcon(
                          AudivaGlyph.album,
                          size: 30,
                          color: palette.accent,
                        ),
                      ),
                    ),
            ),
          ),
          const SizedBox(height: 7),
          Text(
            album,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: palette.text,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
          Text(
            track.artist,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: palette.muted, fontSize: 9),
          ),
        ],
      ),
    ),
  );
}
