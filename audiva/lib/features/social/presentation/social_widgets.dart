import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../../core/theme/audiva_theme.dart';

class SocialHeader extends StatelessWidget {
  const SocialHeader({
    super.key,
    required this.eyebrow,
    required this.title,
    required this.subtitle,
    required this.palette,
  });
  final String eyebrow, title, subtitle;
  final AudivaPalette palette;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 8, bottom: 20),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          eyebrow.toUpperCase(),
          style: TextStyle(
            color: palette.accent,
            fontSize: 10,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.5,
          ),
        ),
        const SizedBox(height: 5),
        Text(
          title,
          style: TextStyle(
            color: palette.text,
            fontSize: 31,
            height: 1.08,
            fontWeight: FontWeight.w800,
            letterSpacing: -.6,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          subtitle,
          style: TextStyle(color: palette.muted, fontSize: 12, height: 1.45),
        ),
      ],
    ),
  );
}

class SocialPanel extends StatelessWidget {
  const SocialPanel({
    super.key,
    required this.palette,
    required this.child,
    this.padding = const EdgeInsets.all(16),
  });
  final AudivaPalette palette;
  final Widget child;
  final EdgeInsetsGeometry padding;
  @override
  Widget build(BuildContext context) => Container(
    padding: padding,
    decoration: BoxDecoration(
      color: palette.surface.withValues(alpha: palette.apple ? .82 : .92),
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: palette.border),
      boxShadow: palette.apple
          ? [
              BoxShadow(
                color: const Color(0xff24364b).withValues(alpha: .06),
                blurRadius: 18,
                offset: const Offset(0, 6),
              ),
            ]
          : null,
    ),
    child: child,
  );
}

class SocialActionRow extends StatelessWidget {
  const SocialActionRow({
    super.key,
    required this.palette,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.trailing,
  });
  final AudivaPalette palette;
  final IconData icon;
  final String title, subtitle;
  final VoidCallback onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.transparent,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(15),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 9),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: palette.accent.withValues(alpha: .12),
                borderRadius: BorderRadius.circular(13),
              ),
              child: Icon(icon, size: 20, color: palette.accent),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      color: palette.text,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: palette.muted,
                      fontSize: 10,
                      height: 1.3,
                    ),
                  ),
                ],
              ),
            ),
            trailing ??
                Icon(
                  CupertinoIcons.chevron_right,
                  size: 15,
                  color: palette.muted,
                ),
          ],
        ),
      ),
    ),
  );
}

class SocialEmptyState extends StatelessWidget {
  const SocialEmptyState({
    super.key,
    required this.palette,
    required this.icon,
    required this.title,
    required this.description,
  });
  final AudivaPalette palette;
  final IconData icon;
  final String title, description;
  @override
  Widget build(BuildContext context) => Column(
    children: [
      Container(
        width: 66,
        height: 66,
        decoration: BoxDecoration(
          color: palette.accent.withValues(alpha: .11),
          shape: BoxShape.circle,
        ),
        child: Icon(icon, size: 29, color: palette.accent),
      ),
      const SizedBox(height: 13),
      Text(
        title,
        textAlign: TextAlign.center,
        style: TextStyle(
          color: palette.text,
          fontSize: 15,
          fontWeight: FontWeight.w800,
        ),
      ),
      const SizedBox(height: 6),
      Text(
        description,
        textAlign: TextAlign.center,
        style: TextStyle(color: palette.muted, fontSize: 11, height: 1.5),
      ),
    ],
  );
}
