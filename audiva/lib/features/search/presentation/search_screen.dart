import 'package:flutter/material.dart';
import '../../../core/theme/audiva_theme.dart';
import '../../library/application/library_controller.dart';
import '../../library/domain/local_track.dart';
import '../../player/application/local_player.dart';
import '../../../core/widgets/audiva_icon.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({
    super.key,
    required this.palette,
    required this.library,
    required this.player,
    this.initialQuery = '',
  });
  final AudivaPalette palette;
  final LibraryController library;
  final LocalPlayer player;
  final String initialQuery;
  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  late final TextEditingController _query;
  List<LocalTrack> _results = [];
  @override
  void initState() {
    super.initState();
    _query = TextEditingController(text: widget.initialQuery);
    _search(_query.text);
  }

  Future<void> _search(String value) async {
    _results = await widget.library.repository.tracks(query: value);
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: widget.palette.background,
    appBar: AppBar(
      backgroundColor: widget.palette.background,
      title: TextField(
        controller: _query,
        autofocus: true,
        decoration: const InputDecoration(
          hintText: 'Rechercher dans vos titres',
        ),
        onChanged: _search,
      ),
    ),
    body: _results.isEmpty
        ? Center(
            child: Text(
              'Aucun titre local trouvé.',
              style: TextStyle(color: widget.palette.muted),
            ),
          )
        : ListView(
            children: _results
                .map(
                  (track) => ListTile(
                    onTap: () => widget.player.playTrack(track, _results),
                    leading: AudivaIcon(
                      AudivaGlyph.album,
                      color: widget.palette.accent,
                    ),
                    title: Text(
                      track.title,
                      style: TextStyle(color: widget.palette.text),
                    ),
                    subtitle: Text(
                      track.artist,
                      style: TextStyle(color: widget.palette.muted),
                    ),
                  ),
                )
                .toList(),
          ),
  );
}
