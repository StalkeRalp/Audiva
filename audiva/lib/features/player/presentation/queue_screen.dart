import 'package:flutter/material.dart';
import '../../../core/theme/audiva_theme.dart';
import '../../../core/widgets/audiva_icon.dart';
import '../application/local_player.dart';

class QueueScreen extends StatelessWidget {
  const QueueScreen({super.key, required this.player, required this.palette});
  final LocalPlayer player;
  final AudivaPalette palette;
  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: player,
    builder: (context, _) {
      final queue = player.queue;
      final currentIndex = player.currentIndex;
      return Scaffold(
        backgroundColor: palette.background,
        appBar: AppBar(
          title: const Text('File d’attente'),
          actions: [
            IconButton(
              tooltip: player.shuffleEnabled
                  ? 'Désactiver le hasard'
                  : 'Lecture aléatoire',
              onPressed: () => player.setShuffle(!player.shuffleEnabled),
              icon: AudivaIcon(
                AudivaGlyph.shuffle,
                color: player.shuffleEnabled ? palette.accent : palette.muted,
              ),
            ),
            IconButton(
              tooltip: switch (player.repeatMode) {
                'off' => 'Répéter le morceau',
                'track' => 'Répéter la file',
                _ => 'Désactiver la répétition',
              },
              onPressed: player.cycleRepeatMode,
              icon: AudivaIcon(
                AudivaGlyph.repeat,
                color: player.repeatMode != 'off'
                    ? palette.accent
                    : palette.muted,
              ),
            ),
          ],
        ),
        body: Column(
          children: [
            if (player.current != null)
              ListTile(
                leading: AudivaIcon(AudivaGlyph.music, color: palette.accent),
                title: Text(
                  'En lecture',
                  style: TextStyle(color: palette.muted, fontSize: 12),
                ),
                subtitle: Text(
                  player.current!.title,
                  style: TextStyle(
                    color: palette.text,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            const Divider(height: 1),
            Expanded(
              child: queue.length <= currentIndex + 1
                  ? Center(
                      child: Text(
                        'Aucun titre suivant.',
                        style: TextStyle(color: palette.muted),
                      ),
                    )
                  : ReorderableListView.builder(
                      itemCount: queue.length - currentIndex - 1,
                      onReorderItem: (oldIndex, newIndex) =>
                          player.reorderQueue(
                            currentIndex + 1 + oldIndex,
                            currentIndex + 1 + newIndex,
                          ),
                      itemBuilder: (context, i) {
                        final index = currentIndex + 1 + i;
                        final track = queue[index];
                        return ListTile(
                          key: ValueKey(track.id),
                          onTap: () => player.playTrack(track, queue),
                          leading: AudivaIcon(
                            AudivaGlyph.album,
                            color: palette.accent,
                          ),
                          title: Text(
                            track.title,
                            style: TextStyle(color: palette.text),
                          ),
                          subtitle: Text(
                            track.artist,
                            style: TextStyle(color: palette.muted),
                          ),
                          trailing: AudivaIcon(
                            AudivaGlyph.more,
                            color: palette.muted,
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      );
    },
  );
}
