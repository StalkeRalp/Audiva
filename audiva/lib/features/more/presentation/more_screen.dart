import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import '../../../core/theme/audiva_theme.dart';
import '../../../core/widgets/audiva_icon.dart';

class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key, required this.palette, required this.onOpen});
  final AudivaPalette palette;
  final ValueChanged<String> onOpen;
  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(18),
    children: [
      Text(
        'VOTRE AUDIVA',
        style: TextStyle(
          color: palette.accent,
          fontWeight: FontWeight.w800,
          letterSpacing: 1.2,
        ),
      ),
      const SizedBox(height: 6),
      Text(
        'Plus',
        style: TextStyle(
          color: palette.text,
          fontSize: 29,
          fontWeight: FontWeight.w800,
        ),
      ),
      const SizedBox(height: 12),
      Text(
        'VOTRE CERCLE',
        style: TextStyle(
          color: palette.muted,
          fontSize: 10,
          fontWeight: FontWeight.w800,
          letterSpacing: 1.2,
        ),
      ),
      const SizedBox(height: 5),
      for (final item in [
        ('Amis', CupertinoIcons.person_2, 'friends'),
        ('Messages', CupertinoIcons.chat_bubble_2, 'messages'),
        ('Notifications', CupertinoIcons.bell, 'notifications'),
      ])
        ListTile(
          onTap: () => onOpen(item.$3),
          leading: Icon(item.$2, color: palette.accent, size: 21),
          title: Text(item.$1, style: TextStyle(color: palette.text)),
          trailing: Icon(
            CupertinoIcons.chevron_right,
            size: 16,
            color: palette.muted,
          ),
        ),
      const SizedBox(height: 14),
      Text(
        'VOTRE MUSIQUE',
        style: TextStyle(
          color: palette.muted,
          fontSize: 10,
          fontWeight: FontWeight.w800,
          letterSpacing: 1.2,
        ),
      ),
      const SizedBox(height: 5),
      for (final item in [
        ('Favoris', AudivaGlyph.favorite, 'favorites'),
        ('Historique', AudivaGlyph.clock, 'history'),
        ('Statistiques', AudivaGlyph.statistics, 'stats'),
        ('Recherche', AudivaGlyph.search, 'search'),
        ('Paramètres', AudivaGlyph.settings, 'settings'),
      ])
        ListTile(
          onTap: () => onOpen(item.$3),
          leading: AudivaIcon(item.$2, color: palette.accent),
          title: Text(item.$1, style: TextStyle(color: palette.text)),
          trailing: AudivaIcon(
            AudivaGlyph.next,
            size: 18,
            color: palette.muted,
          ),
        ),
    ],
  );
}
