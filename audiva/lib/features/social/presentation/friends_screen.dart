import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../core/theme/audiva_theme.dart';
import '../data/supabase_social_service.dart';
import 'social_access.dart';

class FriendsScreen extends StatelessWidget {
  const FriendsScreen({
    super.key,
    required this.palette,
    required this.onOpenChats,
    required this.onOpenNotifications,
  });
  final AudivaPalette palette;
  final VoidCallback onOpenChats, onOpenNotifications;
  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: palette.background,
    appBar: AppBar(
      title: const Text('Amis'),
      actions: [
        IconButton(
          tooltip: 'Messages',
          onPressed: onOpenChats,
          icon: Icon(CupertinoIcons.chat_bubble_2, color: palette.accent),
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
      builder: (service) => _FriendsContent(
        palette: palette,
        service: service,
        onOpenChats: onOpenChats,
      ),
    ),
  );
}

class _FriendsContent extends StatefulWidget {
  const _FriendsContent({
    required this.palette,
    required this.service,
    required this.onOpenChats,
  });
  final AudivaPalette palette;
  final SupabaseSocialService service;
  final VoidCallback onOpenChats;
  @override
  State<_FriendsContent> createState() => _FriendsContentState();
}

class _FriendsContentState extends State<_FriendsContent> {
  List<Map<String, dynamic>> _friends = [], _requests = [], _results = [];
  bool _loading = true;
  String _error = '';
  final _query = TextEditingController();
  @override
  void initState() {
    super.initState();
    _refresh();
  }

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    setState(() {
      _loading = true;
      _error = '';
    });
    try {
      final data = await Future.wait([
        widget.service.friends(),
        widget.service.pendingRequests(),
      ]);
      if (mounted)
        setState(() {
          _friends = data[0];
          _requests = data[1];
          _loading = false;
        });
    } catch (error) {
      if (mounted)
        setState(() {
          _error = 'Chargement social impossible : $error';
          _loading = false;
        });
    }
  }

  Future<void> _search(String query) async {
    if (query.trim().length < 1) {
      setState(() => _results = []);
      return;
    }
    try {
      final results = await widget.service.searchProfiles(query);
      if (mounted) setState(() => _results = results);
    } catch (error) {
      if (mounted) setState(() => _error = 'Recherche indisponible : $error');
    }
  }

  Future<void> _send(String id) async {
    try {
      await widget.service.sendFriendRequest(id);
      await _search(_query.text);
      await _refresh();
    } catch (error) {
      if (mounted) setState(() => _error = 'Demande non envoyée : $error');
    }
  }

  Future<void> _respond(String id, bool accept) async {
    try {
      await widget.service.respondFriendRequest(id, accept);
      await _refresh();
    } catch (error) {
      if (mounted) setState(() => _error = 'Action impossible : $error');
    }
  }

  Future<void> _startChat(String id) async {
    try {
      await widget.service.createDirectConversation(id);
      widget.onOpenChats();
    } catch (error) {
      if (mounted) setState(() => _error = 'Conversation impossible : $error');
    }
  }

  Future<void> _invite() async {
    try {
      final token = await widget.service.createFriendInvitation();
      final link = 'https://audiva-tau.vercel.app/amis?invitation=$token';
      await Clipboard.setData(ClipboardData(text: link));
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Lien d’invitation copié · valable 5 minutes'),
          ),
        );
    } catch (error) {
      if (mounted) setState(() => _error = 'Lien non créé : $error');
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;
    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 30),
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'VOTRE CERCLE AUDIVA',
                      style: TextStyle(
                        color: p.accent,
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.3,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      'Amis',
                      style: TextStyle(
                        color: p.text,
                        fontSize: 30,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Copier un lien d’invitation',
                onPressed: _invite,
                icon: Icon(CupertinoIcons.link, color: p.accent),
              ),
            ],
          ),
          const SizedBox(height: 13),
          TextField(
            controller: _query,
            onChanged: _search,
            decoration: const InputDecoration(
              prefixIcon: Icon(CupertinoIcons.search),
              hintText: 'Rechercher des personnes',
            ),
          ),
          if (_error.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 9),
              child: Text(
                _error,
                style: TextStyle(
                  color: p.apple ? Colors.red.shade700 : Colors.redAccent,
                  fontSize: 11,
                ),
              ),
            ),
          if (_results.isNotEmpty) ...[
            _section('Suggestions', p),
            ..._results.map(
              (person) => _PersonTile(
                palette: p,
                person: person,
                trailing: IconButton(
                  onPressed: () => _send(person['id'] as String),
                  icon: Icon(CupertinoIcons.person_badge_plus, color: p.accent),
                ),
              ),
            ),
          ],
          if (_requests.isNotEmpty) ...[
            _section('Demandes reçues · ${_requests.length}', p),
            ..._requests.map(
              (person) => _PersonTile(
                palette: p,
                person: person,
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: 'Accepter',
                      onPressed: () =>
                          _respond(person['request_id'] as String, true),
                      icon: Icon(
                        CupertinoIcons.checkmark_circle_fill,
                        color: p.accent,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Refuser',
                      onPressed: () =>
                          _respond(person['request_id'] as String, false),
                      icon: Icon(CupertinoIcons.xmark_circle, color: p.muted),
                    ),
                  ],
                ),
              ),
            ),
          ],
          _section('Vos amis · ${_friends.length}', p),
          if (_loading)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(28),
                child: CircularProgressIndicator(),
              ),
            )
          else if (_friends.isEmpty)
            _empty(
              'Trouvez vos amis sur Audiva',
              'Recherchez leur nom d’utilisateur pour envoyer une demande.',
              p,
            )
          else
            ..._friends.map(
              (person) => _PersonTile(
                palette: p,
                person: person,
                trailing: IconButton(
                  tooltip: 'Envoyer un message',
                  onPressed: () => _startChat(person['id'] as String),
                  icon: Icon(CupertinoIcons.chat_bubble, color: p.accent),
                ),
              ),
            ),
          const SizedBox(height: 10),
          Text(
            'Demandes, profils et relations sont protégés par les règles Supabase de votre compte.',
            textAlign: TextAlign.center,
            style: TextStyle(color: p.muted, fontSize: 9),
          ),
        ],
      ),
    );
  }

  Widget _section(String text, AudivaPalette p) => Padding(
    padding: const EdgeInsets.only(top: 20, bottom: 8),
    child: Text(
      text,
      style: TextStyle(
        color: p.text,
        fontSize: 16,
        fontWeight: FontWeight.w800,
      ),
    ),
  );
  Widget _empty(String title, String detail, AudivaPalette p) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 40),
    child: Column(
      children: [
        Icon(CupertinoIcons.person_2, size: 38, color: p.accent),
        const SizedBox(height: 12),
        Text(
          title,
          style: TextStyle(color: p.text, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 5),
        Text(
          detail,
          textAlign: TextAlign.center,
          style: TextStyle(color: p.muted, fontSize: 11),
        ),
      ],
    ),
  );
}

class _PersonTile extends StatelessWidget {
  const _PersonTile({
    required this.palette,
    required this.person,
    required this.trailing,
  });
  final AudivaPalette palette;
  final Map<String, dynamic> person;
  final Widget trailing;
  @override
  Widget build(BuildContext context) {
    final name =
        (person['display_name'] ?? person['username'] ?? 'Utilisateur Audiva')
            .toString();
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: CircleAvatar(
        backgroundColor: palette.raised,
        child: Icon(CupertinoIcons.person_fill, color: palette.accent),
      ),
      title: Text(
        name,
        style: TextStyle(
          color: palette.text,
          fontWeight: FontWeight.w700,
          fontSize: 13,
        ),
      ),
      subtitle: Text(
        '@${person['username'] ?? ''}  ${person['bio'] ?? ''}',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(color: palette.muted, fontSize: 10),
      ),
      trailing: trailing,
    );
  }
}
