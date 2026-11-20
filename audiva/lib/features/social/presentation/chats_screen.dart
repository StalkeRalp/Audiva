import 'dart:async';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/theme/audiva_theme.dart';
import '../../library/data/local_library_repository.dart';
import '../../library/domain/local_track.dart';
import '../../player/application/local_player.dart';
import '../data/supabase_social_service.dart';
import 'social_access.dart';

class ChatsScreen extends StatelessWidget {
  const ChatsScreen({
    super.key,
    required this.palette,
    required this.onOpenFriends,
    required this.onOpenNotifications,
    required this.player,
    required this.repository,
  });
  final AudivaPalette palette;
  final VoidCallback onOpenFriends, onOpenNotifications;
  final LocalPlayer player;
  final LocalLibraryRepository repository;
  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: palette.background,
    appBar: AppBar(
      title: const Text('Messages'),
      actions: [
        IconButton(
          tooltip: 'Amis',
          onPressed: onOpenFriends,
          icon: Icon(CupertinoIcons.person_2, color: palette.accent),
        ),
        IconButton(
          tooltip: 'Notifications',
          onPressed: onOpenNotifications,
          icon: Icon(CupertinoIcons.bell, color: palette.text),
        ),
      ],
    ),
    body: SocialAccess(
      palette: palette,
      builder: (service) => _Conversations(
        service: service,
        palette: palette,
        player: player,
        repository: repository,
      ),
    ),
  );
}

class _Conversations extends StatefulWidget {
  const _Conversations({
    required this.service,
    required this.palette,
    required this.player,
    required this.repository,
  });
  final SupabaseSocialService service;
  final AudivaPalette palette;
  final LocalPlayer player;
  final LocalLibraryRepository repository;
  @override
  State<_Conversations> createState() => _ConversationsState();
}

class _ConversationsState extends State<_Conversations> {
  late Future<List<Map<String, dynamic>>> _items;
  final List<RealtimeChannel> _channels = [];
  @override
  void initState() {
    super.initState();
    _items = widget.service.conversations();
    _channels.add(widget.service.watchMemberships(_reloadOnRealtime));
    _channels.add(widget.service.watchAllMessages(_reloadOnRealtime));
  }

  Future<void> _reloadOnRealtime() async {
    if (mounted) setState(() => _items = widget.service.conversations());
  }

  @override
  void dispose() {
    for (final channel in _channels) {
      unawaited(widget.service.client.removeChannel(channel));
    }
    super.dispose();
  }

  Future<void> _refresh() async {
    setState(() => _items = widget.service.conversations());
    await _items;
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
                    'Impossible de charger les conversations',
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
        final items = snapshot.data!;
        return RefreshIndicator(
          onRefresh: _refresh,
          child: items.isEmpty
              ? ListView(
                  children: [
                    const SizedBox(height: 95),
                    Icon(
                      CupertinoIcons.chat_bubble_2,
                      color: p.accent,
                      size: 42,
                    ),
                    const SizedBox(height: 13),
                    Center(
                      child: Text(
                        'Aucune conversation',
                        style: TextStyle(
                          color: p.text,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Center(
                      child: Text(
                        'Ajoutez un ami pour démarrer un échange.',
                        style: TextStyle(color: p.muted, fontSize: 11),
                      ),
                    ),
                  ],
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(18, 10, 18, 28),
                  itemCount: items.length,
                  separatorBuilder: (_, _) =>
                      Divider(color: p.border, height: 1),
                  itemBuilder: (context, index) {
                    final item = items[index],
                        person = item['participant'] as Map<String, dynamic>?;
                    final name =
                        (person?['display_name'] ??
                                person?['username'] ??
                                'Conversation')
                            .toString();
                    final messages =
                        item['messages'] as List<Map<String, dynamic>>;
                    final last = messages.isEmpty
                        ? 'Démarrez la conversation'
                        : (messages.last['body'] ?? '').toString();
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: CircleAvatar(
                        backgroundColor: p.raised,
                        child: Icon(
                          CupertinoIcons.person_fill,
                          color: p.accent,
                        ),
                      ),
                      title: Text(
                        name,
                        style: TextStyle(
                          color: p.text,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      subtitle: Text(
                        last,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: p.muted, fontSize: 11),
                      ),
                      trailing: Icon(
                        CupertinoIcons.chevron_right,
                        size: 15,
                        color: p.muted,
                      ),
                      onTap: () async {
                        await Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => _Thread(
                              service: widget.service,
                              palette: p,
                              conversation: item,
                              player: widget.player,
                              repository: widget.repository,
                            ),
                          ),
                        );
                        if (mounted) _refresh();
                      },
                    );
                  },
                ),
        );
      },
    );
  }
}

class _Thread extends StatefulWidget {
  const _Thread({
    required this.service,
    required this.palette,
    required this.conversation,
    required this.player,
    required this.repository,
  });
  final SupabaseSocialService service;
  final AudivaPalette palette;
  final Map<String, dynamic> conversation;
  final LocalPlayer player;
  final LocalLibraryRepository repository;
  @override
  State<_Thread> createState() => _ThreadState();
}

class _ThreadState extends State<_Thread> {
  final _controller = TextEditingController();
  final _scroll = ScrollController();
  late List<Map<String, dynamic>> _messages;
  RealtimeChannel? _channel;
  bool _sending = false;
  String _error = '';
  String get _conversationId => widget.conversation['id'] as String;
  @override
  void initState() {
    super.initState();
    _messages = List<Map<String, dynamic>>.from(
      widget.conversation['messages'] as List,
    );
    _channel = widget.service.watchConversation(_conversationId, _reload);
    unawaited(widget.service.markConversationRead(_conversationId));
  }

  @override
  void dispose() {
    _controller.dispose();
    _scroll.dispose();
    if (_channel != null)
      unawaited(widget.service.client.removeChannel(_channel!));
    super.dispose();
  }

  Future<void> _reload() async {
    try {
      final rows = await widget.service.messages(_conversationId);
      if (mounted) setState(() => _messages = rows);
    } catch (_) {}
  }

  Future<void> _send({Map<String, dynamic>? share}) async {
    final text = _controller.text.trim();
    if ((text.isEmpty && share == null) || _sending) return;
    setState(() {
      _sending = true;
      _error = '';
    });
    try {
      final row = await widget.service.sendMessage(
        _conversationId,
        text,
        share: share,
      );
      if (!mounted) return;
      setState(() {
        _messages = [..._messages, row];
        _controller.clear();
      });
      _jumpToBottom();
    } catch (error) {
      if (mounted) setState(() => _error = 'Message non envoyé : $error');
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _shareCurrent() async {
    final track = widget.player.current;
    if (track == null) {
      setState(() => _error = 'Aucun titre à partager.');
      return;
    }
    await _send(
      share: {
        'kind': 'track',
        'id': track.id,
        'title': track.title,
        'subtitle': '${track.artist} · ${track.album}',
        'track': {
          'id': track.id,
          'title': track.title,
          'artist': track.artist,
          'album': track.album,
          'duration': track.durationMs,
        },
      },
    );
  }

  Future<void> _sharePlaylist() async {
    final names = await widget.repository.playlistNames();
    if (!mounted) return;
    if (names.isEmpty) {
      setState(() => _error = 'Aucune playlist locale à partager.');
      return;
    }
    final name = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: widget.palette.surface,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            const ListTile(title: Text('Partager une playlist')),
            ...names.map(
              (name) => ListTile(
                title: Text(name),
                onTap: () => Navigator.pop(context, name),
              ),
            ),
          ],
        ),
      ),
    );
    if (name == null) return;
    final tracks = await widget.repository.playlistTracks(name);
    await _send(
      share: {
        'kind': 'playlist',
        'id': name,
        'title': name,
        'subtitle': '${tracks.length} titres',
        'tracks': tracks
            .map(
              (track) => {
                'id': track.id,
                'title': track.title,
                'artist': track.artist,
                'album': track.album,
                'duration': track.durationMs,
              },
            )
            .toList(),
      },
    );
  }

  Future<void> _openShared(Map<String, dynamic> share) async {
    if (share['kind'] == 'playlist') {
      final localNames = await widget.repository.playlistNames();
      final name = share['id']?.toString() ?? '';
      if (localNames.contains(name)) {
        final playlist = await widget.repository.playlistTracks(name);
        if (playlist.isNotEmpty) {
          await widget.player.playTrack(playlist.first, playlist);
          return;
        }
      }
      final snapshots = (share['tracks'] as List? ?? const [])
          .whereType<Map>()
          .map((row) => Map<String, dynamic>.from(row))
          .toList();
      final library = await widget.repository.tracks();
      final ordered = <LocalTrack>[];
      for (final snapshot in snapshots) {
        final title = snapshot['title']?.toString().toLowerCase() ?? '';
        final artist = snapshot['artist']?.toString().toLowerCase() ?? '';
        final found = library
            .where(
              (track) =>
                  track.title.toLowerCase() == title &&
                  track.artist.toLowerCase() == artist,
            )
            .firstOrNull;
        if (found != null) ordered.add(found);
      }
      if (ordered.isNotEmpty) {
        await widget.player.playTrack(ordered.first, ordered);
        return;
      }
      if (mounted)
        setState(
          () => _error =
              'Aucun titre de cette playlist n’est disponible localement.',
        );
      return;
    }
    final snapshot = share['track'] as Map<String, dynamic>?;
    final title = snapshot?['title']?.toString() ?? '';
    final artist = snapshot?['artist']?.toString() ?? '';
    final tracks = await widget.repository.tracks();
    final matching = tracks
        .where(
          (track) =>
              snapshot?['id'] == track.id ||
              (title.isNotEmpty &&
                  track.title.toLowerCase() == title.toLowerCase() &&
                  (artist.isEmpty ||
                      track.artist.toLowerCase() == artist.toLowerCase())),
        )
        .toList();
    if (matching.isEmpty) {
      if (mounted)
        setState(
          () => _error =
              'Ce titre partagé n’est pas présent dans votre bibliothèque locale.',
        );
      return;
    }
    await widget.player.playTrack(matching.first, matching);
  }

  void _jumpToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients)
        _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.palette,
        person = widget.conversation['participant'] as Map<String, dynamic>?;
    final name = (person?['display_name'] ?? person?['username'] ?? 'Messages')
        .toString();
    return Scaffold(
      backgroundColor: p.background,
      appBar: AppBar(title: Text(name)),
      body: Column(
        children: [
          Expanded(
            child: ListView.builder(
              controller: _scroll,
              padding: const EdgeInsets.all(14),
              itemCount: _messages.length,
              itemBuilder: (context, index) {
                final message = _messages[index],
                    mine = message['sender_id'] == widget.service.userId,
                    deleted = message['deleted_at'] != null;
                final payload =
                    message['payload'] as Map<String, dynamic>? ?? {};
                final share = payload['share'] as Map<String, dynamic>?;
                return Align(
                  alignment: mine
                      ? Alignment.centerRight
                      : Alignment.centerLeft,
                  child: GestureDetector(
                    onTap: share == null || deleted
                        ? null
                        : () => _openShared(share),
                    onLongPress: mine && !deleted
                        ? () => _messageOptions(message)
                        : null,
                    child: Container(
                      margin: const EdgeInsets.symmetric(vertical: 4),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 13,
                        vertical: 10,
                      ),
                      constraints: const BoxConstraints(maxWidth: 300),
                      decoration: BoxDecoration(
                        color: mine
                            ? p.accent.withValues(alpha: .18)
                            : p.surface,
                        borderRadius: BorderRadius.circular(15),
                        border: Border.all(color: p.border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (share != null)
                            Row(
                              children: [
                                Icon(
                                  share['kind'] == 'playlist'
                                      ? CupertinoIcons.music_note_list
                                      : CupertinoIcons.music_note,
                                  size: 18,
                                  color: p.accent,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        share['title']?.toString() ??
                                            'Titre partagé',
                                        style: TextStyle(
                                          color: p.text,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                      Text(
                                        share['subtitle']?.toString() ?? '',
                                        style: TextStyle(
                                          color: p.muted,
                                          fontSize: 10,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          if ((message['body'] ?? '').toString().isNotEmpty)
                            Text(
                              deleted
                                  ? 'Message supprimé'
                                  : message['body'].toString(),
                              style: TextStyle(color: p.text, fontSize: 13),
                            ),
                          if (share != null)
                            Text(
                              'Toucher pour ouvrir si le contenu est disponible localement',
                              style: TextStyle(color: p.muted, fontSize: 9),
                            ),
                          if (message['edited_at'] != null)
                            Text(
                              'modifié',
                              style: TextStyle(color: p.muted, fontSize: 9),
                            ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          if (_error.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Text(
                _error,
                style: TextStyle(
                  color: p.apple ? Colors.red.shade700 : Colors.redAccent,
                  fontSize: 10,
                ),
              ),
            ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(4, 6, 10, 8),
              child: Row(
                children: [
                  IconButton(
                    tooltip: 'Partager une playlist',
                    onPressed: _sharePlaylist,
                    icon: Icon(CupertinoIcons.music_note_list, color: p.accent),
                  ),
                  IconButton(
                    tooltip: 'Partager le titre en cours',
                    onPressed: _shareCurrent,
                    icon: Icon(CupertinoIcons.music_note, color: p.accent),
                  ),
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      minLines: 1,
                      maxLines: 4,
                      decoration: const InputDecoration(hintText: 'Message'),
                    ),
                  ),
                  IconButton(
                    onPressed: _sending ? null : () => _send(),
                    icon: Icon(
                      CupertinoIcons.arrow_up_circle_fill,
                      color: p.accent,
                      size: 28,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _messageOptions(Map<String, dynamic> message) async {
    final selected = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: widget.palette.surface,
      builder: (context) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(CupertinoIcons.pencil),
              title: const Text('Modifier'),
              onTap: () => Navigator.pop(context, 'edit'),
            ),
            ListTile(
              leading: const Icon(CupertinoIcons.trash),
              title: const Text('Supprimer pour tous'),
              onTap: () => Navigator.pop(context, 'delete'),
            ),
          ],
        ),
      ),
    );
    if (selected == 'delete') {
      await widget.service.softDeleteMessage(message['id'] as String);
      await _reload();
    }
    if (selected == 'edit' && mounted) {
      _controller.text = message['body']?.toString() ?? '';
      final text = await showDialog<String>(
        context: context,
        builder: (context) {
          final edit = TextEditingController(text: _controller.text);
          return AlertDialog(
            title: const Text('Modifier le message'),
            content: TextField(controller: edit, autofocus: true, maxLines: 5),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Annuler'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, edit.text),
                child: const Text('Enregistrer'),
              ),
            ],
          );
        },
      );
      if (text != null) {
        await widget.service.editMessage(message['id'] as String, text);
        _controller.clear();
        await _reload();
      }
    }
  }
}
