import 'dart:io';
import 'package:flutter/material.dart';
import '../../../core/theme/audiva_theme.dart';
import '../../../core/widgets/audiva_icon.dart';
import '../../player/application/local_player.dart';
import '../application/library_controller.dart';
import '../domain/local_track.dart';

class LibraryScreen extends StatefulWidget {
  const LibraryScreen({
    super.key,
    required this.palette,
    required this.library,
    required this.player,
  });
  final AudivaPalette palette;
  final LibraryController library;
  final LocalPlayer player;
  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  String query = '';
  @override
  Widget build(BuildContext context) {
    final c = widget.palette;
    return AnimatedBuilder(
      animation: widget.library,
      builder: (context, _) => ListView(
        padding: const EdgeInsets.fromLTRB(18, 22, 18, 150),
        children: [
          Text(
            'VOTRE MUSIQUE',
            style: TextStyle(
              color: c.accent,
              letterSpacing: 1.5,
              fontSize: 12,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            'Bibliothèque',
            style: TextStyle(
              color: c.text,
              fontSize: 30,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            decoration: const InputDecoration(
              hintText: 'Rechercher titres, artistes, albums',
            ),
            onChanged: (value) {
              query = value;
              widget.library.refresh(query: value);
            },
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _ActionButton(
                  label: 'Importer des titres',
                  icon: AudivaGlyph.music,
                  palette: c,
                  onTap: widget.library.importFiles,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _ActionButton(
                  label: 'Importer un dossier',
                  icon: AudivaGlyph.folder,
                  palette: c,
                  onTap: widget.library.importFolder,
                ),
              ),
            ],
          ),
          const SizedBox(height: 9),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: widget.library.rescanFolder,
                  icon: AudivaIcon(
                    AudivaGlyph.folder,
                    size: 18,
                    color: c.accent,
                  ),
                  label: const Text('Actualiser le dossier'),
                ),
              ),
              const SizedBox(width: 9),
              IconButton.filledTonal(
                tooltip: 'Vider la bibliothèque locale',
                onPressed: widget.library.tracks.isEmpty
                    ? null
                    : () => _clearLibrary(context),
                icon: const Icon(Icons.delete_sweep_outlined),
              ),
            ],
          ),
          if (widget.library.error.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(
                widget.library.error,
                style: TextStyle(color: c.secondary),
              ),
            ),
          const SizedBox(height: 22),
          Row(
            children: [
              Text(
                'Titres',
                style: TextStyle(
                  fontSize: 20,
                  color: c.text,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              Text(
                '${widget.library.tracks.length}',
                style: TextStyle(color: c.muted),
              ),
            ],
          ),
          if (widget.library.loading && widget.library.tracks.isEmpty)
            const Padding(
              padding: EdgeInsets.all(30),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (widget.library.tracks.isEmpty)
            _EmptyLibrary(palette: c, onImport: widget.library.importFiles)
          else
            ...widget.library.tracks.map(
              (track) => _TrackRow(
                track: track,
                palette: c,
                library: widget.library,
                player: widget.player,
                queue: widget.library.tracks,
                onDelete: () => _deleteTrack(context, track),
              ),
            ),
          const SizedBox(height: 24),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Playlists locales',
                  style: TextStyle(
                    fontSize: 20,
                    color: c.text,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: widget.library.tracks.isEmpty
                    ? null
                    : () => _createPlaylist(context),
                icon: AudivaIcon(AudivaGlyph.add, size: 18, color: c.accent),
                label: Text('Créer', style: TextStyle(color: c.accent)),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (widget.library.playlists.isEmpty)
            Text(
              'Les dossiers importés apparaîtront ici comme playlists.',
              style: TextStyle(color: c.muted),
            )
          else
            ...widget.library.playlists.map(
              (name) => ListTile(
                contentPadding: EdgeInsets.zero,
                onTap: () => _openPlaylist(context, name),
                leading: AudivaIcon(AudivaGlyph.album, color: c.accent),
                title: Text(name, style: TextStyle(color: c.text)),
                trailing: PopupMenuButton<String>(
                  onSelected: (action) async {
                    if (action == 'rename') {
                      await _renamePlaylist(context, name);
                    }
                    if (action == 'delete' &&
                        context.mounted &&
                        await _confirm(context, 'Supprimer « $name » ?')) {
                      await widget.library.repository.deletePlaylist(name);
                      await widget.library.refresh(query: query);
                    }
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'rename', child: Text('Renommer')),
                    PopupMenuItem(value: 'delete', child: Text('Supprimer')),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _createPlaylist(BuildContext context) async {
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Nouvelle playlist'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'Nom de la playlist'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.pop(dialogContext, controller.text.trim()),
            child: const Text('Créer'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (name == null || name.isEmpty || !context.mounted) return;
    final selected = await _selectTracks(
      context,
      title: 'Ajouter des titres',
      initial: const [],
    );
    if (selected == null) return;
    await widget.library.repository.createPlaylist(name, selected);
    await widget.library.refresh(query: query);
  }

  Future<void> _renamePlaylist(BuildContext context, String oldName) async {
    final controller = TextEditingController(text: oldName);
    final value = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Renommer la playlist'),
        content: TextField(controller: controller, autofocus: true),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: const Text('Enregistrer'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (value == null || value.isEmpty) return;
    await widget.library.repository.renamePlaylist(oldName, value);
    await widget.library.refresh(query: query);
  }

  Future<void> _deleteTrack(BuildContext context, LocalTrack track) async {
    if (!await _confirm(
      context,
      'Supprimer « ${track.title} » de cet appareil ?',
    )) {
      return;
    }
    await widget.player.forgetTrack(track.id);
    await widget.library.deleteTrack(track.id);
  }

  Future<void> _clearLibrary(BuildContext context) async {
    if (!await _confirm(
      context,
      'Effacer tous les morceaux, playlists, favoris et historique locaux ?',
    )) {
      return;
    }
    await widget.player.stopAndClear();
    await widget.library.clearLibrary();
  }

  Future<bool> _confirm(BuildContext context, String message) async =>
      await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Confirmer'),
          content: Text(message),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Annuler'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Continuer'),
            ),
          ],
        ),
      ) ??
      false;

  Future<List<LocalTrack>?> _selectTracks(
    BuildContext context, {
    required String title,
    required List<LocalTrack> initial,
  }) async {
    final selected = initial.map((track) => track.id).toSet();
    return showDialog<List<LocalTrack>>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: Text(title),
          content: SizedBox(
            width: 420,
            child: ListView(
              shrinkWrap: true,
              children: widget.library.tracks
                  .map(
                    (track) => CheckboxListTile(
                      value: selected.contains(track.id),
                      title: Text(track.title),
                      subtitle: Text(track.artist),
                      onChanged: (value) => setState(() {
                        if (value == true) {
                          selected.add(track.id);
                        } else {
                          selected.remove(track.id);
                        }
                      }),
                    ),
                  )
                  .toList(),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Annuler'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(
                ctx,
                widget.library.tracks
                    .where((track) => selected.contains(track.id))
                    .toList(),
              ),
              child: const Text('Valider'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openPlaylist(BuildContext context, String name) async {
    final tracks = await widget.library.repository.playlistTracks(name);
    if (!context.mounted) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => Scaffold(
          backgroundColor: widget.palette.background,
          appBar: AppBar(title: Text(name)),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () async {
              final selected = await _selectTracks(
                context,
                title: 'Ajouter des titres',
                initial: tracks,
              );
              if (selected == null) return;
              await widget.library.repository.addTracksToPlaylist(
                name,
                selected,
              );
              if (context.mounted) Navigator.pop(context);
            },
            icon: const Icon(Icons.playlist_add),
            label: const Text('Modifier les titres'),
          ),
          body: tracks.isEmpty
              ? Center(
                  child: Text(
                    'Cette playlist est vide.',
                    style: TextStyle(color: widget.palette.muted),
                  ),
                )
              : ListView(
                  children: tracks
                      .map(
                        (track) => ListTile(
                          onTap: () => widget.player.playTrack(track, tracks),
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
                          trailing: IconButton(
                            tooltip: 'Retirer de la playlist',
                            onPressed: () async {
                              await widget.library.repository
                                  .removeTrackFromPlaylist(name, track.id);
                              if (context.mounted) Navigator.pop(context);
                              if (context.mounted) _openPlaylist(context, name);
                            },
                            icon: const Icon(Icons.remove_circle_outline),
                          ),
                        ),
                      )
                      .toList(),
                ),
        ),
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({
    required this.label,
    required this.icon,
    required this.palette,
    required this.onTap,
  });
  final String label;
  final AudivaGlyph icon;
  final AudivaPalette palette;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Material(
    color: palette.raised,
    borderRadius: BorderRadius.circular(15),
    child: InkWell(
      borderRadius: BorderRadius.circular(15),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AudivaIcon(icon, size: 23, color: palette.accent),
            const SizedBox(height: 9),
            Text(
              label,
              style: TextStyle(
                color: palette.text,
                fontWeight: FontWeight.w700,
                fontSize: 13,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _EmptyLibrary extends StatelessWidget {
  const _EmptyLibrary({required this.palette, required this.onImport});
  final AudivaPalette palette;
  final VoidCallback onImport;
  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(top: 14),
    padding: const EdgeInsets.all(22),
    decoration: BoxDecoration(
      color: palette.surface,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: palette.border),
    ),
    child: Column(
      children: [
        AudivaIcon(AudivaGlyph.music, size: 34, color: palette.accent),
        const SizedBox(height: 8),
        Text(
          'Ajoutez votre musique',
          style: TextStyle(
            color: palette.text,
            fontSize: 17,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Les morceaux importés restent sur cet appareil et sont accessibles hors ligne.',
          textAlign: TextAlign.center,
          style: TextStyle(color: palette.muted),
        ),
        const SizedBox(height: 13),
        FilledButton(
          onPressed: onImport,
          child: const Text('Choisir des fichiers'),
        ),
      ],
    ),
  );
}

class _TrackRow extends StatelessWidget {
  const _TrackRow({
    required this.track,
    required this.palette,
    required this.library,
    required this.player,
    required this.queue,
    required this.onDelete,
  });
  final LocalTrack track;
  final AudivaPalette palette;
  final LibraryController library;
  final LocalPlayer player;
  final List<LocalTrack> queue;
  final VoidCallback onDelete;
  @override
  Widget build(BuildContext context) => FutureBuilder<bool>(
    future: library.isFavorite(track.id),
    builder: (context, snapshot) => ListTile(
      contentPadding: EdgeInsets.zero,
      onTap: () => player.playTrack(track, queue),
      leading: Container(
        width: 48,
        height: 48,
        decoration: BoxDecoration(
          color: palette.raised,
          borderRadius: BorderRadius.circular(11),
        ),
        child: track.coverPath != null && File(track.coverPath!).existsSync()
            ? ClipRRect(
                borderRadius: BorderRadius.circular(11),
                child: Image.file(File(track.coverPath!), fit: BoxFit.cover),
              )
            : AudivaIcon(AudivaGlyph.album, color: palette.accent),
      ),
      title: Text(
        track.title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(color: palette.text, fontWeight: FontWeight.w700),
      ),
      subtitle: Text(
        [track.artist, track.album]
            .where((s) => s.isNotEmpty)
            .join(' · ')
            .ifEmpty('Informations non renseignées'),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(color: palette.muted),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            onPressed: () async {
              await library.toggleFavorite(track);
              if (context.mounted) (context as Element).markNeedsBuild();
            },
            icon: AudivaIcon(
              AudivaGlyph.favorite,
              color: snapshot.data == true ? palette.secondary : palette.muted,
            ),
          ),
          IconButton(
            tooltip: 'Supprimer',
            onPressed: onDelete,
            icon: Icon(Icons.delete_outline, color: palette.muted),
          ),
        ],
      ),
    ),
  );
}

extension on String {
  String ifEmpty(String other) => isEmpty ? other : this;
}
