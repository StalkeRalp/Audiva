import 'dart:io';
import 'package:flutter/material.dart';
import '../../../core/theme/audiva_theme.dart';
import '../../../core/widgets/audiva_icon.dart';
import '../../../core/widgets/audiva_slider.dart';
import '../application/local_player.dart';
import '../data/lyrics_repository.dart';
import 'automix_settings_sheet.dart';
import 'lyrics_screen.dart';
import 'queue_screen.dart';

class PlayerScreen extends StatelessWidget {
  const PlayerScreen({
    super.key,
    required this.player,
    required this.palette,
    required this.lyrics,
  });
  final LocalPlayer player;
  final AudivaPalette palette;
  final LyricsRepository lyrics;

  String _time(Duration value) =>
      '${value.inMinutes}:${(value.inSeconds % 60).toString().padLeft(2, '0')}';

  void _openLyrics(BuildContext context) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) =>
          LyricsScreen(player: player, repository: lyrics, palette: palette),
    ),
  );
  void _openQueue(BuildContext context) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => QueueScreen(player: player, palette: palette),
    ),
  );

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: player,
    builder: (context, _) {
      final track = player.current;
      if (track == null) {
        return Scaffold(
          appBar: AppBar(),
          body: Center(
            child: Text(
              'Aucun titre en lecture.',
              style: TextStyle(color: palette.muted),
            ),
          ),
        );
      }
      final duration = player.duration;
      final maxPosition = duration.inMilliseconds > 0
          ? duration.inMilliseconds.toDouble()
          : 1.0;
      final coverColor = player.dynamicArtwork ? player.dominantColor : null;
      final upper = palette.apple
          ? Color.lerp(Colors.white, coverColor ?? palette.accent, .11)!
          : Color.lerp(
              palette.background,
              coverColor ?? palette.accent,
              coverColor == null ? .04 : .32,
            )!;
      final lower = palette.apple
          ? Color.lerp(
              const Color(0xfff4f6f8),
              coverColor ?? palette.secondary,
              .16,
            )!
          : Color.lerp(
              palette.background,
              coverColor ?? palette.secondary,
              coverColor == null ? .12 : .28,
            )!;

      return Scaffold(
        backgroundColor: palette.background,
        appBar: AppBar(
          title: const Text('En lecture'),
          actions: [
            IconButton(
              tooltip: 'Paroles',
              onPressed: () => _openLyrics(context),
              icon: AudivaIcon(AudivaGlyph.music, color: palette.text),
            ),
            IconButton(
              tooltip: 'File d’attente',
              onPressed: () => _openQueue(context),
              icon: AudivaIcon(AudivaGlyph.queue, color: palette.text),
            ),
            IconButton(
              tooltip: 'Mix et apparence',
              onPressed: () => showModalBottomSheet<void>(
                context: context,
                isScrollControlled: true,
                backgroundColor: palette.surface,
                builder: (_) =>
                    AutoMixSettingsSheet(player: player, palette: palette),
              ),
              icon: AudivaIcon(AudivaGlyph.settings, color: palette.text),
            ),
          ],
        ),
        body: AnimatedContainer(
          duration: const Duration(milliseconds: 850),
          curve: Curves.easeInOutCubic,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [upper, lower],
            ),
          ),
          child: SafeArea(
            top: false,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(22, 12, 22, 30),
              children: [
                AspectRatio(
                  aspectRatio: 1,
                  child: Container(
                    decoration: BoxDecoration(
                      color: palette.raised,
                      borderRadius: BorderRadius.circular(
                        palette.apple ? 26 : 20,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: (coverColor ?? palette.accent).withValues(
                            alpha: palette.apple ? .17 : .23,
                          ),
                          blurRadius: 45,
                          spreadRadius: 2,
                        ),
                      ],
                    ),
                    child:
                        track.coverPath != null &&
                            File(track.coverPath!).existsSync()
                        ? ClipRRect(
                            borderRadius: BorderRadius.circular(
                              palette.apple ? 26 : 20,
                            ),
                            child: Image.file(
                              File(track.coverPath!),
                              fit: BoxFit.cover,
                            ),
                          )
                        : Center(
                            child: AudivaIcon(
                              AudivaGlyph.album,
                              size: 72,
                              color: palette.accent,
                            ),
                          ),
                  ),
                ),
                const SizedBox(height: 22),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            track.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: palette.text,
                              fontSize: 23,
                              height: 1.12,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 5),
                          Text(
                            track.artist.isEmpty
                                ? 'Fichier local'
                                : track.artist,
                            style: TextStyle(
                              color: palette.apple
                                  ? const Color(0xff252b33)
                                  : palette.muted,
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          if (track.album.isNotEmpty)
                            Text(
                              track.album,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: palette.apple
                                    ? const Color(0xff343b44)
                                    : palette.muted,
                                fontSize: 14,
                              ),
                            ),
                          if (track.bpm != null)
                            Text(
                              '${track.bpm!.round()} BPM · tags du fichier',
                              style: TextStyle(
                                color: palette.muted,
                                fontSize: 11,
                              ),
                            ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Afficher les paroles',
                      onPressed: () => _openLyrics(context),
                      icon: AudivaIcon(
                        AudivaGlyph.music,
                        size: 26,
                        color: palette.accent,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                AudivaSlider(
                  value: player.position.inMilliseconds / maxPosition,
                  label: 'Progression du morceau',
                  palette: palette,
                  formatValue: (value) => _time(
                    Duration(
                      milliseconds: (value * duration.inMilliseconds).round(),
                    ),
                  ),
                  onChanged: (value) => player.seek(
                    Duration(milliseconds: (value * maxPosition).round()),
                  ),
                ),
                Row(
                  children: [
                    Text(
                      _time(player.position),
                      style: TextStyle(color: palette.muted, fontSize: 12),
                    ),
                    const Spacer(),
                    Text(
                      _time(duration),
                      style: TextStyle(color: palette.muted, fontSize: 12),
                    ),
                  ],
                ),
                const SizedBox(height: 5),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    IconButton(
                      onPressed: () =>
                          player.setShuffle(!player.shuffleEnabled),
                      icon: AudivaIcon(
                        AudivaGlyph.shuffle,
                        color: player.shuffleEnabled
                            ? palette.accent
                            : palette.muted,
                      ),
                    ),
                    const SizedBox(width: 10),
                    IconButton(
                      onPressed: player.previous,
                      icon: AudivaIcon(
                        AudivaGlyph.previous,
                        size: 31,
                        color: palette.text,
                      ),
                    ),
                    const SizedBox(width: 15),
                    Material(
                      color: palette.accent,
                      shape: const CircleBorder(),
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: player.toggle,
                        child: Padding(
                          padding: const EdgeInsets.all(17),
                          child: AudivaIcon(
                            player.playing
                                ? AudivaGlyph.pause
                                : AudivaGlyph.play,
                            size: 30,
                            color: palette.apple
                                ? Colors.white
                                : palette.background,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 15),
                    IconButton(
                      onPressed: player.next,
                      icon: AudivaIcon(
                        AudivaGlyph.next,
                        size: 31,
                        color: palette.text,
                      ),
                    ),
                    const SizedBox(width: 10),
                    IconButton(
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
                const SizedBox(height: 10),
                Row(
                  children: [
                    AudivaIcon(
                      AudivaGlyph.music,
                      color: palette.muted,
                      size: 18,
                    ),
                    Expanded(
                      child: AudivaSlider(
                        value: player.volume,
                        label: 'Volume',
                        palette: palette,
                        formatValue: (value) => '${(value * 100).round()}%',
                        onChanged: player.setVolume,
                      ),
                    ),
                    Text(
                      '${(player.volume * 100).round()}%',
                      style: TextStyle(color: palette.muted, fontSize: 12),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: player.queue.length < 2
                            ? null
                            : player.mixNow,
                        icon: AudivaIcon(
                          AudivaGlyph.shuffle,
                          size: 18,
                          color: palette.accent,
                        ),
                        label: const Text('Mixer maintenant'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton.tonalIcon(
                        onPressed: () => _openQueue(context),
                        icon: AudivaIcon(
                          AudivaGlyph.queue,
                          size: 18,
                          color: palette.accent,
                        ),
                        label: const Text('File d’attente'),
                      ),
                    ),
                  ],
                ),
                if (player.isMixing)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      'Transition en cours · fondu croisé',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: palette.accent,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                const SizedBox(height: 14),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    'Apple Mix automatique',
                    style: TextStyle(
                      color: palette.text,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  subtitle: Text(
                    'Transition de ${player.automaticFadeTrigger.inSeconds} s · ${player.mixMode == 'intelligent' ? 'intelligente' : 'crossfade'}',
                    style: TextStyle(color: palette.muted, fontSize: 12),
                  ),
                  value: player.autoMixEnabled,
                  onChanged: (value) => player.setAutoMix(enabled: value),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}
