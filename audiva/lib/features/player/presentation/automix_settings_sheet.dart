import 'package:flutter/material.dart';
import '../../../core/theme/audiva_theme.dart';
import '../../../core/widgets/audiva_icon.dart';
import '../application/local_player.dart';

class AutoMixSettingsSheet extends StatelessWidget {
  const AutoMixSettingsSheet({
    super.key,
    required this.player,
    required this.palette,
  });
  final LocalPlayer player;
  final AudivaPalette palette;
  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: player,
    builder: (context, _) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  AudivaIcon(AudivaGlyph.shuffle, color: palette.accent),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Mix & ambiance',
                      style: TextStyle(
                        color: palette.text,
                        fontSize: 21,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: AudivaIcon(AudivaGlyph.close, color: palette.muted),
                  ),
                ],
              ),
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
                  'Enchaîne le prochain morceau dans les dernières secondes.',
                  style: TextStyle(color: palette.muted, fontSize: 12),
                ),
                value: player.autoMixEnabled,
                onChanged: (value) => player.setAutoMix(enabled: value),
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Type de transition',
                  style: TextStyle(
                    color: palette.text,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(height: 6),
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(
                    value: 'intelligent',
                    label: Text('Intelligente'),
                  ),
                  ButtonSegment(value: 'crossfade', label: Text('Crossfade')),
                ],
                selected: {player.mixMode},
                onSelectionChanged: (value) =>
                    player.setAutoMix(mode: value.first),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Durée du fondu',
                      style: TextStyle(color: palette.text),
                    ),
                  ),
                  Text(
                    '${player.transitionDuration.inSeconds}s',
                    style: TextStyle(
                      color: palette.accent,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              Slider(
                value: player.mixIntensity,
                min: .5,
                max: 1.5,
                divisions: 4,
                onChanged: (value) => player.setAutoMix(intensity: value),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  'Garder la fin du morceau',
                  style: TextStyle(color: palette.text),
                ),
                subtitle: Text(
                  'Raccourcit le fondu pour laisser plus de temps au titre actuel.',
                  style: TextStyle(color: palette.muted, fontSize: 12),
                ),
                value: player.keepSongEnds,
                onChanged: (value) => player.setAutoMix(keepEnds: value),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  'Beatmatching',
                  style: TextStyle(color: palette.text),
                ),
                subtitle: Text(
                  player.hasTempoPair
                      ? 'Synchronise les tempos compatibles présents dans les tags.'
                      : 'Disponible quand les deux fichiers contiennent un BPM vérifiable.',
                  style: TextStyle(color: palette.muted, fontSize: 12),
                ),
                value: player.beatmatchingEnabled,
                onChanged: player.hasTempoPair
                    ? (value) => player.setAutoMix(beatmatching: value)
                    : null,
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  'Pochette dynamique',
                  style: TextStyle(color: palette.text),
                ),
                subtitle: Text(
                  'Adapte l’ambiance du lecteur aux couleurs réelles de la pochette.',
                  style: TextStyle(color: palette.muted, fontSize: 12),
                ),
                value: player.dynamicArtwork,
                onChanged: player.setDynamicArtwork,
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
