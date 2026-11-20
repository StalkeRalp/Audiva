import 'package:flutter/material.dart';
import '../../../core/theme/audiva_theme.dart';
import '../../../core/widgets/audiva_icon.dart';
import '../../../core/widgets/audiva_slider.dart';
import '../application/local_player.dart';
import '../data/lyrics_repository.dart';
import 'player_screen.dart';

class MiniPlayer extends StatelessWidget {
  const MiniPlayer({
    super.key,
    required this.player,
    required this.palette,
    required this.lyrics,
  });
  final LocalPlayer player;
  final AudivaPalette palette;
  final LyricsRepository lyrics;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: player,
    builder: (context, _) {
      final track = player.current;
      if (track == null) return const SizedBox.shrink();
      final total = player.duration.inMilliseconds;
      final value = total <= 0
          ? 0.0
          : (player.position.inMilliseconds / total).clamp(0.0, 1.0);
      return Material(
        color: palette.surface,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AudivaSlider(
              value: value,
              compact: true,
              label: 'Progression du morceau',
              palette: palette,
              formatValue: (next) =>
                  '${(Duration(milliseconds: (next * total).round()).inMinutes)}:${(Duration(milliseconds: (next * total).round()).inSeconds % 60).toString().padLeft(2, '0')}',
              onChanged: (next) =>
                  player.seek(Duration(milliseconds: (next * total).round())),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 5),
              child: Row(
                children: [
                  Expanded(
                    child: InkWell(
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => PlayerScreen(
                            player: player,
                            palette: palette,
                            lyrics: lyrics,
                          ),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            track.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: palette.text,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            track.artist.isEmpty
                                ? 'Fichier local'
                                : track.artist,
                            maxLines: 1,
                            style: TextStyle(
                              color: palette.muted,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: player.previous,
                    icon: AudivaIcon(
                      AudivaGlyph.previous,
                      size: 20,
                      color: palette.text,
                    ),
                  ),
                  IconButton(
                    onPressed: player.toggle,
                    icon: AudivaIcon(
                      player.playing ? AudivaGlyph.pause : AudivaGlyph.play,
                      size: 24,
                      color: palette.accent,
                    ),
                  ),
                  IconButton(
                    onPressed: player.next,
                    icon: AudivaIcon(
                      AudivaGlyph.next,
                      size: 20,
                      color: palette.text,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    },
  );
}
