import 'dart:async';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/theme/audiva_theme.dart';
import '../data/supabase_social_service.dart';
import 'social_access.dart';

class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({
    super.key,
    required this.palette,
    required this.onOpenSettings,
    required this.onOpenFriends,
    required this.onOpenChats,
  });
  final AudivaPalette palette;
  final VoidCallback onOpenSettings, onOpenFriends, onOpenChats;
  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: palette.background,
    appBar: AppBar(
      title: const Text('Notifications'),
      actions: [
        IconButton(
          tooltip: 'Réglages',
          onPressed: onOpenSettings,
          icon: Icon(CupertinoIcons.settings, color: palette.text),
        ),
      ],
    ),
    body: SocialAccess(
      palette: palette,
      builder: (service) => _NotificationsContent(
        palette: palette,
        service: service,
        onFriends: onOpenFriends,
        onChats: onOpenChats,
        onSettings: onOpenSettings,
      ),
    ),
  );
}

class _NotificationsContent extends StatefulWidget {
  const _NotificationsContent({
    required this.palette,
    required this.service,
    required this.onFriends,
    required this.onChats,
    required this.onSettings,
  });
  final AudivaPalette palette;
  final SupabaseSocialService service;
  final VoidCallback onFriends, onChats, onSettings;
  @override
  State<_NotificationsContent> createState() => _NotificationsContentState();
}

class _NotificationsContentState extends State<_NotificationsContent> {
  late Future<List<Map<String, dynamic>>> _items;
  late Future<Map<String, dynamic>?> _streak;
  RealtimeChannel? _channel;
  @override
  void initState() {
    super.initState();
    _reload();
    _channel = widget.service.watchNotifications(_refreshOnRealtime);
  }

  Future<void> _refreshOnRealtime() async {
    if (mounted) setState(_reload);
  }

  @override
  void dispose() {
    if (_channel != null)
      unawaited(widget.service.client.removeChannel(_channel!));
    super.dispose();
  }

  void _reload() {
    _items = widget.service.notifications();
    _streak = widget.service.streak();
  }

  Future<void> _refresh() async {
    setState(_reload);
    await Future.wait([_items, _streak]);
  }

  Future<void> _mark(Map<String, dynamic> item) async {
    if (item['read_at'] == null)
      await widget.service.markNotificationRead(item['id'] as String);
    await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _items,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Impossible de charger les notifications',
                    style: TextStyle(
                      color: widget.palette.text,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${snapshot.error}',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: widget.palette.muted, fontSize: 11),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: _refresh,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Réessayer'),
                  ),
                ],
              ),
            ),
          );
        }
        if (!snapshot.hasData)
          return const Center(child: CircularProgressIndicator());
        final rows = snapshot.data!;
        return RefreshIndicator(
          onRefresh: _refresh,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 30),
            children: [
              Text(
                'RESTEZ CONNECTÉ',
                style: TextStyle(
                  color: p.accent,
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.3,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                'Notifications',
                style: TextStyle(
                  color: p.text,
                  fontSize: 29,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 14),
              FutureBuilder<Map<String, dynamic>?>(
                future: _streak,
                builder: (context, streak) {
                  final data = streak.data;
                  return Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: p.surface,
                      border: Border.all(color: p.border),
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          CupertinoIcons.flame_fill,
                          color: p.accent,
                          size: 25,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${data?['current_days'] ?? 0} jours de suite',
                                style: TextStyle(
                                  color: p.text,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              Text(
                                'Votre série Audiva',
                                style: TextStyle(color: p.muted, fontSize: 10),
                              ),
                            ],
                          ),
                        ),
                        Text(
                          'Record ${data?['longest_days'] ?? 0}',
                          style: TextStyle(
                            color: p.accent,
                            fontWeight: FontWeight.w700,
                            fontSize: 10,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
              const SizedBox(height: 18),
              if (rows.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 42),
                  child: Column(
                    children: [
                      Icon(CupertinoIcons.bell, size: 39, color: p.accent),
                      const SizedBox(height: 10),
                      Text(
                        'Tout est calme pour le moment',
                        style: TextStyle(
                          color: p.text,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        'Demandes d’amitié, messages et activités apparaîtront ici.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: p.muted, fontSize: 11),
                      ),
                    ],
                  ),
                )
              else
                ...rows.map((row) {
                  final kind = row['kind'] as String? ?? 'system';
                  final payload = row['payload'] as Map<String, dynamic>? ?? {};
                  return ListTile(
                    onTap: () => _mark(row),
                    leading: CircleAvatar(
                      backgroundColor: p.accent.withValues(alpha: .13),
                      child: Icon(_icon(kind), color: p.accent, size: 19),
                    ),
                    title: Text(
                      _title(kind),
                      style: TextStyle(
                        color: p.text,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    subtitle: Text(
                      _body(kind, payload),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: p.muted, fontSize: 10),
                    ),
                    trailing: row['read_at'] == null
                        ? Container(
                            width: 7,
                            height: 7,
                            decoration: BoxDecoration(
                              color: p.accent,
                              shape: BoxShape.circle,
                            ),
                          )
                        : null,
                  );
                }),
              const SizedBox(height: 10),
              TextButton.icon(
                onPressed: widget.onFriends,
                icon: const Icon(CupertinoIcons.person_2),
                label: const Text('Ouvrir mes amis'),
              ),
              TextButton.icon(
                onPressed: widget.onChats,
                icon: const Icon(CupertinoIcons.chat_bubble_2),
                label: const Text('Ouvrir mes messages'),
              ),
              TextButton.icon(
                onPressed: widget.onSettings,
                icon: const Icon(CupertinoIcons.settings),
                label: const Text('Réglages'),
              ),
            ],
          ),
        );
      },
    );
  }

  IconData _icon(String kind) => switch (kind) {
    'friend_request' => CupertinoIcons.person_badge_plus,
    'friend_accepted' => CupertinoIcons.person_crop_circle_badge_checkmark,
    'message' => CupertinoIcons.chat_bubble_2,
    'playlist_shared' => CupertinoIcons.music_note_list,
    'streak' => CupertinoIcons.flame_fill,
    'reaction' => CupertinoIcons.heart_fill,
    _ => CupertinoIcons.info_circle,
  };
  String _title(String kind) => switch (kind) {
    'friend_request' => 'Demande d’amitié',
    'friend_accepted' => 'Amitié acceptée',
    'message' => 'Nouveau message',
    'playlist_shared' => 'Playlist partagée',
    'streak' => 'Série Audiva',
    'reaction' => 'Réaction à votre message',
    _ => 'Information Audiva',
  };
  String _body(String kind, Map<String, dynamic> payload) => switch (kind) {
    'streak' => '${payload['days'] ?? 1} jours d’activité consécutive.',
    'reaction' => 'Une réaction a été ajoutée à votre message.',
    'friend_request' => 'Une personne souhaite rejoindre votre cercle.',
    'friend_accepted' => 'Votre demande a été acceptée.',
    'message' => 'Vous avez reçu un message privé.',
    'playlist_shared' => 'Une playlist a été partagée avec vous.',
    _ => 'Consultez votre activité Audiva.',
  };
}
