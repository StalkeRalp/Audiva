import 'package:flutter/material.dart';
import '../../../core/theme/audiva_theme.dart';
import '../../library/data/local_library_repository.dart';
import '../../library/domain/local_track.dart';
import '../../library/presentation/local_track_list.dart';
import '../../player/application/local_player.dart';

class FavoritesScreen extends StatefulWidget {
  const FavoritesScreen({
    super.key,
    required this.palette,
    required this.player,
    required this.repository,
  });
  final AudivaPalette palette;
  final LocalPlayer player;
  final LocalLibraryRepository repository;
  @override
  State<FavoritesScreen> createState() => _FavoritesScreenState();
}

class _FavoritesScreenState extends State<FavoritesScreen> {
  late Future<List<LocalTrack>> _favorites;
  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _favorites = widget.repository.favorites();
  }

  void _retry() => setState(() {
    _load();
  });

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: widget.palette.background,
    appBar: AppBar(title: const Text('Favoris')),
    body: FutureBuilder<List<LocalTrack>>(
      future: _favorites,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done)
          return const Center(child: CircularProgressIndicator());
        if (snapshot.hasError)
          return _LoadError(
            message: '${snapshot.error}',
            palette: widget.palette,
            onRetry: _retry,
          );
        return LocalTrackList(
          tracks: snapshot.data ?? const [],
          palette: widget.palette,
          player: widget.player,
          emptyMessage: 'Aucun favori pour le moment.',
        );
      },
    ),
  );
}

class _LoadError extends StatelessWidget {
  const _LoadError({
    required this.message,
    required this.palette,
    required this.onRetry,
  });
  final String message;
  final AudivaPalette palette;
  final VoidCallback onRetry;
  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'Impossible de charger les favoris',
            style: TextStyle(color: palette.text, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(color: palette.muted, fontSize: 11),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh),
            label: const Text('Réessayer'),
          ),
        ],
      ),
    ),
  );
}
