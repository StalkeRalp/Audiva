import 'package:audio_service/audio_service.dart';
import 'local_player.dart';

/// Bridges Audiva's existing two-deck local player to OS media controls.
class LocalAudioHandler extends BaseAudioHandler
    with QueueHandler, SeekHandler {
  LocalAudioHandler(this.player) {
    player.addListener(_sync);
    _sync();
  }

  final LocalPlayer player;
  String _lastQueueKey = '';
  String? _lastCurrentId;

  void _sync() {
    final tracks = player.queue;
    final queueKey = tracks.map((track) => track.id).join('|');
    if (queueKey != _lastQueueKey) {
      final items = tracks
          .map(
            (track) => MediaItem(
              id: track.id,
              title: track.title,
              artist: track.artist.isEmpty ? 'Fichier local' : track.artist,
              album: track.album,
              duration: Duration(milliseconds: track.durationMs),
              artUri: track.coverPath == null
                  ? null
                  : Uri.file(track.coverPath!),
            ),
          )
          .toList(growable: false);
      queue.add(items);
      _lastQueueKey = queueKey;
    }
    final current = player.current;
    if (current?.id != _lastCurrentId) {
      mediaItem.add(
        current == null
            ? null
            : MediaItem(
                id: current.id,
                title: current.title,
                artist: current.artist.isEmpty
                    ? 'Fichier local'
                    : current.artist,
                album: current.album,
                duration: player.duration,
                artUri: current.coverPath == null
                    ? null
                    : Uri.file(current.coverPath!),
              ),
      );
      _lastCurrentId = current?.id;
    }
    playbackState.add(
      PlaybackState(
        controls: [
          MediaControl.skipToPrevious,
          player.playing ? MediaControl.pause : MediaControl.play,
          MediaControl.skipToNext,
        ],
        systemActions: const {MediaAction.seek},
        androidCompactActionIndices: const [0, 1, 2],
        processingState: player.current == null
            ? AudioProcessingState.idle
            : AudioProcessingState.ready,
        playing: player.playing,
        updatePosition: player.position,
        bufferedPosition: player.position,
        queueIndex: player.currentIndex < 0 ? null : player.currentIndex,
        speed: 1,
      ),
    );
  }

  @override
  Future<void> play() => player.resume();

  @override
  Future<void> pause() => player.pause();

  @override
  Future<void> seek(Duration position) => player.seek(position);

  @override
  Future<void> skipToNext() => player.next();

  @override
  Future<void> skipToPrevious() => player.previous();

  @override
  Future<void> skipToQueueItem(int index) async {
    final tracks = player.queue;
    if (index < 0 || index >= tracks.length) return;
    await player.playTrack(tracks[index], tracks);
  }

  @override
  Future<void> stop() async {
    await player.pause();
    await super.stop();
  }

  @override
  Future<void> onTaskRemoved() async {
    // Keep playback alive when the user dismisses Audiva from recent apps.
  }

  @override
  Future<void> customAction(String name, [Map<String, dynamic>? extras]) async {
    if (name == 'toggle') await player.toggle();
  }

  void dispose() => player.removeListener(_sync);
}
