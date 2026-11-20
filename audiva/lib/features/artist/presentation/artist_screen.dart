import 'dart:io';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/audiva_theme.dart';
import '../../../core/widgets/audiva_icon.dart';
import '../../library/domain/local_track.dart';
import '../../player/application/local_player.dart';

class ArtistScreen extends StatelessWidget {
  const ArtistScreen({
    super.key,
    required this.name,
    required this.tracks,
    required this.palette,
    required this.player,
  });
  final String name;
  final List<LocalTrack> tracks;
  final AudivaPalette palette;
  final LocalPlayer player;

  @override
  Widget build(BuildContext context) {
    final albums = <String, List<LocalTrack>>{};
    for (final track in tracks) {
      albums
          .putIfAbsent(
            track.album.trim().isEmpty ? 'Sans album' : track.album.trim(),
            () => [],
          )
          .add(track);
    }
    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(title: const Text('Artiste')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 34),
        children: [
          Container(
            height: 255,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: palette.raised,
              borderRadius: BorderRadius.circular(24),
            ),
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (tracks.firstOrNull?.coverPath != null &&
                    File(tracks.first.coverPath!).existsSync())
                  Image.file(File(tracks.first.coverPath!), fit: BoxFit.cover),
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.transparent,
                        Colors.black.withValues(alpha: .82),
                      ],
                    ),
                  ),
                ),
                Positioned(
                  left: 20,
                  right: 20,
                  bottom: 19,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'ARTISTE DE VOTRE COLLECTION',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: .8),
                          fontSize: 9,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.2,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 30,
                          height: 1.08,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        '${tracks.length} titres · ${albums.length} albums',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: .82),
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: tracks.isEmpty
                ? null
                : () => player.playTrack(tracks.first, tracks),
            icon: const Icon(CupertinoIcons.play_fill),
            label: const Text('Lire les titres de cet artiste'),
          ),
          const SizedBox(height: 19),
          _heading('Informations disponibles', palette),
          Container(
            margin: const EdgeInsets.only(top: 9),
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
              color: palette.surface,
              border: Border.all(color: palette.border),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Text(
              'Audiva utilise ici les métadonnées intégrées à votre musique. Une biographie vérifiée et des informations professionnelles en ligne ne sont pas encore disponibles hors connexion.',
              style: TextStyle(color: palette.muted, fontSize: 12, height: 1.5),
            ),
          ),
          const SizedBox(height: 21),
          _heading('Discographie', palette),
          for (final album in albums.entries) ...[
            Padding(
              padding: const EdgeInsets.only(top: 12, bottom: 6),
              child: Text(
                album.key,
                style: TextStyle(
                  color: palette.text,
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            ...album.value.asMap().entries.map(
              (entry) => ListTile(
                contentPadding: EdgeInsets.zero,
                leading: SizedBox(
                  width: 48,
                  height: 48,
                  child:
                      entry.value.coverPath != null &&
                          File(entry.value.coverPath!).existsSync()
                      ? ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: Image.file(
                            File(entry.value.coverPath!),
                            fit: BoxFit.cover,
                          ),
                        )
                      : Container(
                          decoration: BoxDecoration(
                            color: palette.raised,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: AudivaIcon(
                            AudivaGlyph.album,
                            color: palette.accent,
                          ),
                        ),
                ),
                title: Text(
                  entry.value.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: palette.text,
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
                subtitle: Text(
                  _duration(entry.value.durationMs),
                  style: TextStyle(color: palette.muted, fontSize: 10),
                ),
                trailing: Icon(
                  CupertinoIcons.play_circle,
                  color: palette.accent,
                ),
                onTap: () => player.playTrack(entry.value, album.value),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _heading(String text, AudivaPalette p) => Text(
    text,
    style: TextStyle(color: p.text, fontSize: 19, fontWeight: FontWeight.w800),
  );
  String _duration(int ms) => ms <= 0
      ? 'Durée inconnue'
      : '${ms ~/ 60000}:${((ms ~/ 1000) % 60).toString().padLeft(2, '0')}';
}
