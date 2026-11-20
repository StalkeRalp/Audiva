import 'package:flutter/material.dart';
import '../../../core/theme/audiva_theme.dart';
import '../../../core/widgets/audiva_icon.dart';
import '../../library/domain/local_track.dart';
import '../application/local_player.dart';
import '../data/lyrics_repository.dart';
import '../domain/lyrics_document.dart';

class LyricsScreen extends StatefulWidget {
  const LyricsScreen({
    super.key,
    required this.player,
    required this.repository,
    required this.palette,
  });
  final LocalPlayer player;
  final LyricsRepository repository;
  final AudivaPalette palette;
  @override
  State<LyricsScreen> createState() => _LyricsScreenState();
}

class _LyricsScreenState extends State<LyricsScreen> {
  LyricsDocument? _document;
  bool _loading = true, _translated = false, _translationBusy = false;
  String _message = '';
  int _activeLine = -1;
  final ScrollController _scroll = ScrollController();
  LocalTrack? _loadedTrack;

  @override
  void initState() {
    super.initState();
    widget.player.addListener(_onPlayback);
    _load();
  }

  @override
  void dispose() {
    widget.player.removeListener(_onPlayback);
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load({bool refresh = false}) async {
    final track = widget.player.current;
    if (track == null ||
        (!refresh && _loadedTrack?.id == track.id && _document != null)) {
      return;
    }
    setState(() {
      _loading = true;
      _message = '';
      _translated = false;
      _loadedTrack = track;
    });
    final doc = await widget.repository.load(track, refresh: refresh);
    if (!mounted || widget.player.current?.id != track.id) return;
    setState(() {
      _document = doc;
      _loading = false;
      if (doc.offline) {
        _message =
            'Hors ligne : seules les paroles déjà enregistrées sont disponibles.';
      }
    });
    _syncActiveLine();
  }

  void _onPlayback() {
    if (_loadedTrack?.id != widget.player.current?.id) {
      _load();
    } else {
      _syncActiveLine();
    }
  }

  void _syncActiveLine() {
    final lines = _document?.lines ?? const <LyricLine>[];
    if (lines.isEmpty) return;
    var index = -1;
    for (var i = 0; i < lines.length; i++) {
      if (lines[i].at <=
          widget.player.position + const Duration(milliseconds: 120)) {
        index = i;
      } else {
        break;
      }
    }
    if (index == _activeLine) return;
    _activeLine = index;
    if (index >= 0 && _scroll.hasClients) {
      final offset = (index * 76.0 - _scroll.position.viewportDimension * .42)
          .clamp(0.0, _scroll.position.maxScrollExtent);
      _scroll.animateTo(
        offset,
        duration: const Duration(milliseconds: 420),
        curve: Curves.easeOutCubic,
      );
    }
    if (mounted) setState(() {});
  }

  Future<void> _translate() async {
    final track = widget.player.current;
    final doc = _document;
    if (track == null || doc == null) return;
    if (doc.translations.isNotEmpty) {
      setState(() => _translated = !_translated);
      return;
    }
    setState(() {
      _translationBusy = true;
      _message = '';
    });
    try {
      final translations = await widget.repository.translate(track, doc);
      if (mounted) {
        setState(() {
          _document = LyricsDocument(
            lines: doc.lines,
            plainText: doc.plainText,
            source: doc.source,
            translations: translations,
            instrumental: doc.instrumental,
          );
          _translated = true;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(
          () => _message = error.toString().replaceFirst('Exception: ', ''),
        );
      }
    } finally {
      if (mounted) setState(() => _translationBusy = false);
    }
  }

  Future<void> _manualSearch() async {
    final track = widget.player.current;
    if (track == null) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: widget.palette.surface,
      builder: (_) => _LyricsSearchSheet(
        track: track,
        repository: widget.repository,
        palette: widget.palette,
        onSelected: () async {
          setState(() => _document = null);
          await _load();
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = widget.palette;
    final track = widget.player.current;
    final doc = _document;
    final dominant = widget.player.dynamicArtwork
        ? widget.player.dominantColor
        : null;
    final start = palette.apple ? const Color(0xfff7f8fa) : palette.background;
    final end = dominant == null
        ? palette.background
        : Color.alphaBlend(
            dominant.withValues(alpha: palette.apple ? .12 : .35),
            palette.background,
          );
    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(
        title: const Text('Paroles'),
        actions: [
          IconButton(
            tooltip: 'Rechercher manuellement',
            onPressed: _manualSearch,
            icon: AudivaIcon(AudivaGlyph.search, color: palette.text),
          ),
          IconButton(
            tooltip: 'Actualiser',
            onPressed: _loading ? null : () => _load(refresh: true),
            icon: AudivaIcon(AudivaGlyph.music, color: palette.text),
          ),
        ],
      ),
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [start, end],
          ),
        ),
        child: track == null
            ? Center(
                child: Text(
                  'Aucun titre en lecture.',
                  style: TextStyle(color: palette.muted),
                ),
              )
            : Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 5),
                    child: Column(
                      children: [
                        Text(
                          track.title,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: palette.text,
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          track.artist,
                          style: TextStyle(color: palette.muted, fontSize: 13),
                        ),
                        if (doc != null)
                          Text(
                            doc.source,
                            style: TextStyle(
                              color: palette.muted,
                              fontSize: 11,
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (_loading) const LinearProgressIndicator(minHeight: 2),
                  if (_message.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 6,
                      ),
                      child: Text(
                        _message,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: palette.secondary,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  Expanded(
                    child: _loading && doc == null
                        ? Center(
                            child: CircularProgressIndicator(
                              color: palette.accent,
                            ),
                          )
                        : doc == null
                        ? const SizedBox.shrink()
                        : doc.instrumental
                        ? Center(
                            child: Text(
                              'Version instrumentale',
                              style: TextStyle(
                                color: palette.muted,
                                fontSize: 18,
                              ),
                            ),
                          )
                        : doc.lines.isNotEmpty
                        ? ListView.builder(
                            controller: _scroll,
                            padding: const EdgeInsets.fromLTRB(23, 20, 23, 50),
                            itemExtent: 76,
                            itemCount: doc.lines.length,
                            itemBuilder: (context, index) {
                              final active = index == _activeLine;
                              final original = doc.lines[index].text;
                              final text =
                                  _translated && index < doc.translations.length
                                  ? doc.translations[index]
                                  : original;
                              return AnimatedDefaultTextStyle(
                                duration: const Duration(milliseconds: 240),
                                style: TextStyle(
                                  color: active
                                      ? Colors.white
                                      : (palette.apple
                                            ? palette.text
                                            : palette.muted),
                                  fontSize: active ? 21 : 18,
                                  fontWeight: active
                                      ? FontWeight.w800
                                      : FontWeight.w500,
                                  height: 1.25,
                                  shadows: active
                                      ? [
                                          Shadow(
                                            color: Colors.black.withValues(
                                              alpha: .88,
                                            ),
                                            blurRadius: 6,
                                          ),
                                        ]
                                      : const [],
                                ),
                                child: Align(
                                  alignment: Alignment.centerLeft,
                                  child: Text(
                                    text,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              );
                            },
                          )
                        : SingleChildScrollView(
                            padding: const EdgeInsets.all(22),
                            child: Text(
                              _translated && doc.translations.isNotEmpty
                                  ? doc.translations.join('\n')
                                  : (doc.plainText.isNotEmpty
                                        ? doc.plainText
                                        : 'Aucune parole trouvée. Utilisez la recherche manuelle pour choisir un résultat.'),
                              style: TextStyle(
                                color: palette.apple
                                    ? palette.text
                                    : palette.muted,
                                height: 1.8,
                                fontSize: 18,
                              ),
                            ),
                          ),
                  ),
                  if (doc != null &&
                      (doc.plainText.isNotEmpty || doc.lines.isNotEmpty))
                    Padding(
                      padding: const EdgeInsets.fromLTRB(18, 0, 18, 15),
                      child: Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: _translationBusy ? null : _translate,
                              icon: AudivaIcon(
                                AudivaGlyph.music,
                                size: 18,
                                color: palette.accent,
                              ),
                              label: Text(
                                _translationBusy
                                    ? 'Traduction…'
                                    : _translated
                                    ? 'Afficher l’original'
                                    : 'Traduire en français',
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          IconButton(
                            tooltip: 'Aller à la ligne synchronisée',
                            onPressed: () {
                              if (_activeLine >= 0 && doc.lines.isNotEmpty) {
                                widget.player.seek(doc.lines[_activeLine].at);
                              }
                            },
                            icon: AudivaIcon(
                              AudivaGlyph.play,
                              color: palette.accent,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
      ),
    );
  }
}

class _LyricsSearchSheet extends StatefulWidget {
  const _LyricsSearchSheet({
    required this.track,
    required this.repository,
    required this.palette,
    required this.onSelected,
  });
  final LocalTrack track;
  final LyricsRepository repository;
  final AudivaPalette palette;
  final Future<void> Function() onSelected;
  @override
  State<_LyricsSearchSheet> createState() => _LyricsSearchSheetState();
}

class _LyricsSearchSheetState extends State<_LyricsSearchSheet> {
  late final TextEditingController _query = TextEditingController(
    text: '${widget.track.artist} ${widget.track.title}',
  );
  List<LyricsCandidate> _results = [];
  bool _busy = false;
  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    if (_query.text.trim().isEmpty) return;
    setState(() {
      _busy = true;
      _results = [];
    });
    try {
      final results = await widget.repository.search(_query.text.trim());
      if (mounted) setState(() => _results = results);
    } catch (_) {
      if (mounted) setState(() => _results = []);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Padding(
      padding: EdgeInsets.fromLTRB(
        18,
        14,
        18,
        MediaQuery.viewInsetsOf(context).bottom + 18,
      ),
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * .72,
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Rechercher les paroles',
                    style: TextStyle(
                      color: widget.palette.text,
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: AudivaIcon(
                    AudivaGlyph.close,
                    color: widget.palette.muted,
                  ),
                ),
              ],
            ),
            TextField(
              controller: _query,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _search(),
              decoration: const InputDecoration(hintText: 'Artiste et titre'),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _busy ? null : _search,
                icon: AudivaIcon(
                  AudivaGlyph.search,
                  color: widget.palette.accent,
                ),
                label: const Text('Rechercher'),
              ),
            ),
            const SizedBox(height: 8),
            if (_busy) const LinearProgressIndicator(),
            Expanded(
              child: _results.isEmpty
                  ? Center(
                      child: Text(
                        'Les résultats correspondants s’afficheront ici.',
                        style: TextStyle(color: widget.palette.muted),
                      ),
                    )
                  : ListView.builder(
                      itemCount: _results.length,
                      itemBuilder: (context, index) {
                        final candidate = _results[index];
                        return ListTile(
                          title: Text(
                            candidate.trackName,
                            style: TextStyle(color: widget.palette.text),
                          ),
                          subtitle: Text(
                            '${candidate.artistName} · ${candidate.albumName}',
                            style: TextStyle(color: widget.palette.muted),
                          ),
                          trailing: AudivaIcon(
                            candidate.syncedLyrics.isNotEmpty
                                ? AudivaGlyph.clock
                                : AudivaGlyph.music,
                            color: widget.palette.accent,
                          ),
                          onTap: () async {
                            await widget.repository.selectCandidate(
                              widget.track,
                              candidate,
                            );
                            if (!context.mounted) return;
                            Navigator.pop(context);
                            await widget.onSelected();
                          },
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    ),
  );
}
