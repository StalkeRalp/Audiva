import 'package:flutter/material.dart';
import '../../../core/theme/audiva_theme.dart';
import '../../../core/widgets/audiva_icon.dart';

class ShazamScreen extends StatelessWidget {
  const ShazamScreen({super.key, required this.palette});
  final AudivaPalette palette;
  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AudivaIcon(AudivaGlyph.music, size: 55, color: palette.accent),
          const SizedBox(height: 14),
          Text(
            'Reconnaissance musicale',
            style: TextStyle(
              color: palette.text,
              fontSize: 22,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'La détection Shazam nécessite un service de reconnaissance audio dédié. Vos fichiers locaux restent accessibles hors ligne dans la bibliothèque.',
            textAlign: TextAlign.center,
            style: TextStyle(color: palette.muted),
          ),
        ],
      ),
    ),
  );
}
