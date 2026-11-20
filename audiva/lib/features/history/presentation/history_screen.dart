import 'package:flutter/material.dart';
import '../../../core/theme/audiva_theme.dart';
import '../../library/data/local_library_repository.dart';
import '../../library/domain/local_track.dart';
import '../../library/presentation/local_track_list.dart';
import '../../player/application/local_player.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({
    super.key,
    required this.palette,
    required this.player,
    required this.repository,
  });
  final AudivaPalette palette;
  final LocalPlayer player;
  final LocalLibraryRepository repository;
  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  late Future<List<LocalTrack>> _history;
  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _history = widget.repository.recentTracks();
  }

  void _retry() => setState(() {
    _load();
  });

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: widget.palette.background,
    appBar: AppBar(title: const Text('Historique')),
    body: FutureBuilder<List<LocalTrack>>(
      future: _history,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done)
          return const Center(child: CircularProgressIndicator());
        if (snapshot.hasError)
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Impossible de charger l’historique',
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
                    onPressed: _retry,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Réessayer'),
                  ),
                ],
              ),
            ),
          );
        return LocalTrackList(
          tracks: snapshot.data ?? const [],
          palette: widget.palette,
          player: widget.player,
          emptyMessage: 'L’historique se remplira à la lecture.',
        );
      },
    ),
  );
}
