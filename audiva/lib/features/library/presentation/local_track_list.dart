import 'dart:io';
import 'package:flutter/material.dart';
import '../../../core/theme/audiva_theme.dart';
import '../../../core/widgets/audiva_icon.dart';
import '../../player/application/local_player.dart';
import '../domain/local_track.dart';

class LocalTrackList extends StatelessWidget {
  const LocalTrackList({
    super.key,
    required this.tracks,
    required this.palette,
    required this.player,
    this.emptyMessage = 'Aucun morceau à afficher.',
  });
  final List<LocalTrack> tracks;
  final AudivaPalette palette;
  final LocalPlayer player;
  final String emptyMessage;
  @override
  Widget build(BuildContext context) => tracks.isEmpty
      ? Center(
          child: Text(emptyMessage, style: TextStyle(color: palette.muted)),
        )
      : ListView(
          children: tracks.asMap().entries.map((entry) {
            final track = entry.value;
            return ListTile(
              onTap: () => player.playTrack(track, tracks),
              leading: SizedBox(
                width: 48,
                height: 48,
                child:
                    track.coverPath != null &&
                        File(track.coverPath!).existsSync()
                    ? ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Image.file(
                          File(track.coverPath!),
                          fit: BoxFit.cover,
                        ),
                      )
                    : AudivaIcon(AudivaGlyph.album, color: palette.accent),
              ),
              title: Text(
                track.title,
                style: TextStyle(
                  color: palette.text,
                  fontWeight: FontWeight.w600,
                ),
              ),
              subtitle: Text(
                track.artist,
                style: TextStyle(color: palette.muted),
              ),
            );
          }).toList(),
        );
}
