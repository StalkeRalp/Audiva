import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../../core/theme/audiva_theme.dart';
import '../../social/presentation/social_widgets.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({
    super.key,
    required this.palette,
    required this.appleTheme,
    required this.onToggleTheme,
    this.onOpenFriends,
    this.onOpenChats,
    this.onOpenNotifications,
  });
  final AudivaPalette palette;
  final bool appleTheme;
  final VoidCallback onToggleTheme;
  final VoidCallback? onOpenFriends, onOpenChats, onOpenNotifications;

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.fromLTRB(18, 14, 18, 30),
    children: [
      SocialHeader(
        eyebrow: 'AUDIVA',
        title: 'Réglages',
        subtitle: 'Personnalisez votre écoute et votre expérience.',
        palette: palette,
      ),
      _sectionLabel('APPARENCE', palette),
      SocialPanel(
        palette: palette,
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 7),
        child: Row(
          children: [
            Container(
              width: 41,
              height: 41,
              decoration: BoxDecoration(
                color: palette.secondary.withValues(alpha: .12),
                borderRadius: BorderRadius.circular(13),
              ),
              child: Icon(
                Icons.palette_outlined,
                color: palette.secondary,
                size: 20,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Apparence Apple',
                    style: TextStyle(
                      color: palette.text,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    'Interface claire, inspirée d’iOS.',
                    style: TextStyle(color: palette.muted, fontSize: 10),
                  ),
                ],
              ),
            ),
            CupertinoSwitch(
              value: appleTheme,
              onChanged: (_) => onToggleTheme(),
              activeTrackColor: palette.accent,
            ),
          ],
        ),
      ),
      const SizedBox(height: 20),
      _sectionLabel('VOTRE CERCLE', palette),
      SocialPanel(
        palette: palette,
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 4),
        child: Column(
          children: [
            if (onOpenFriends != null)
              SocialActionRow(
                palette: palette,
                icon: CupertinoIcons.person_2,
                title: 'Amis',
                subtitle: 'Votre cercle et vos demandes',
                onTap: onOpenFriends!,
              ),
            if (onOpenChats != null) ...[
              Divider(height: 1, color: palette.border),
              SocialActionRow(
                palette: palette,
                icon: CupertinoIcons.chat_bubble_2,
                title: 'Messages',
                subtitle: 'Vos conversations privées',
                onTap: onOpenChats!,
              ),
            ],
            if (onOpenNotifications != null) ...[
              Divider(height: 1, color: palette.border),
              SocialActionRow(
                palette: palette,
                icon: CupertinoIcons.bell,
                title: 'Notifications',
                subtitle: 'Activité et demandes reçues',
                onTap: onOpenNotifications!,
              ),
            ],
          ],
        ),
      ),
      const SizedBox(height: 20),
      _sectionLabel('LECTURE ET STOCKAGE', palette),
      SocialPanel(
        palette: palette,
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 6),
        child: Column(
          children: [
            _InfoRow(
              palette: palette,
              icon: CupertinoIcons.music_note,
              title: 'Musique locale',
              subtitle: 'Les fichiers importés restent sur cet appareil.',
            ),
            Divider(height: 1, color: palette.border),
            _InfoRow(
              palette: palette,
              icon: CupertinoIcons.cloud_download,
              title: 'Disponible hors ligne',
              subtitle:
                  'Bibliothèque, favoris, playlists et historique sont conservés localement.',
            ),
          ],
        ),
      ),
      const SizedBox(height: 20),
      Center(
        child: Text(
          'AUDIVA  ·  VERSION MOBILE',
          style: TextStyle(
            color: palette.muted,
            fontSize: 9,
            letterSpacing: 1.1,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    ],
  );

  static Widget _sectionLabel(String value, AudivaPalette palette) => Padding(
    padding: const EdgeInsets.only(left: 5, bottom: 8),
    child: Text(
      value,
      style: TextStyle(
        color: palette.muted,
        fontSize: 9,
        letterSpacing: 1.2,
        fontWeight: FontWeight.w800,
      ),
    ),
  );
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.palette,
    required this.icon,
    required this.title,
    required this.subtitle,
  });
  final AudivaPalette palette;
  final IconData icon;
  final String title, subtitle;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 11),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 19, color: palette.accent),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  color: palette.text,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                subtitle,
                style: TextStyle(
                  color: palette.muted,
                  fontSize: 10,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}
