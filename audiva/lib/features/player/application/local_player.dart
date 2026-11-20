import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:just_waveform/just_waveform.dart';
import '../../library/domain/local_track.dart';
import '../../library/domain/library_repository.dart';
import '../data/audio_analysis_service.dart';

class LocalPlayer extends ChangeNotifier {
  LocalPlayer(this._library) {
    for (var i = 0; i < _players.length; i++) {
      final slot = i;
      _players[slot].positionStream.listen((position) {
        if (slot != _activeSlot) return;
        if (DateTime.now().difference(_lastSessionWrite) >=
            const Duration(seconds: 3)) {
          _persistSession();
        }
        final now = DateTime.now();
        if (playing &&
            current != null &&
            now.difference(_lastHistoryWrite) >= const Duration(seconds: 15)) {
          final elapsed = now.difference(_lastHistoryWrite).inSeconds;
          _lastHistoryWrite = now;
          _library.updateLatestPlayDuration(current!.id, elapsed);
        }
        if (autoMixEnabled &&
            !_mixing &&
            _nextIndex() != null &&
            duration > Duration.zero &&
            duration - position <= automaticFadeTrigger) {
          mixNow();
        }
        notifyListeners();
      });
      _players[slot].playerStateStream.listen((state) {
        if (slot == _activeSlot &&
            state.processingState == ProcessingState.completed &&
            !_mixing) {
          _advanceAtEnd();
        }
        notifyListeners();
      });
      _players[slot].durationStream.listen((_) => notifyListeners());
    }
  }

  final LibraryRepository _library;
  final AudioAnalysisService _audioAnalysis = AudioAnalysisService();
  final Map<String, Waveform?> _waveforms = {};
  final List<AudioPlayer> _players = [AudioPlayer(), AudioPlayer()];
  List<LocalTrack> _queue = [];
  int _activeSlot = 0, currentIndex = -1;
  String? _preloadedTrackId;
  int? _shuffleNextIndex;
  Timer? _fadeTimer;
  DateTime _lastSessionWrite = DateTime.fromMillisecondsSinceEpoch(0);
  DateTime _lastHistoryWrite = DateTime.now();
  bool _mixing = false,
      autoMixEnabled = false,
      beatmatchingEnabled = false,
      keepSongEnds = false,
      shuffleEnabled = false,
      dynamicArtwork = true;
  String mixMode = 'intelligent';
  String repeatMode = 'off';
  double mixIntensity = 1, volume = .8;
  Color? dominantColor;
  LocalTrack? current;

  AudioPlayer get _active => _players[_activeSlot];
  AudioPlayer get _standby => _players[1 - _activeSlot];
  List<LocalTrack> get queue => List.unmodifiable(_queue);
  bool get playing => _active.playing;
  bool get isMixing => _mixing;
  bool get repeatQueue => repeatMode == 'queue';
  Duration get position => _active.position;
  Duration get duration => _active.duration ?? Duration.zero;
  Duration get transitionDuration {
    final upcoming = _nextIndex();
    if (mixMode == 'crossfade') {
      return Duration(milliseconds: (6000 * mixIntensity).round());
    }
    if (current?.bpm != null &&
        upcoming != null &&
        _queue[upcoming].bpm != null) {
      final ratio = current!.bpm! / _queue[upcoming].bpm!;
      return Duration(
        milliseconds:
            ((ratio >= .94 && ratio <= 1.06 ? 10000 : 6000) * mixIntensity)
                .round(),
      );
    }
    if (upcoming != null &&
        current?.musicalKey != null &&
        _queue[upcoming].musicalKey != null) {
      return Duration(
        milliseconds:
            ((_keysCompatible(
                          current!.musicalKey!,
                          _queue[upcoming].musicalKey!,
                        )
                        ? 10000
                        : 5500) *
                    mixIntensity)
                .round(),
      );
    }
    final genreA = current?.genre.trim().toLowerCase() ?? '';
    final genreB = upcoming == null
        ? ''
        : _queue[upcoming].genre.trim().toLowerCase();
    var base = (genreA.isNotEmpty && genreA == genreB ? 9000 : 7000).toDouble();
    final outgoing = current == null ? null : _waveforms[current!.id];
    final nextTrack = upcoming == null ? null : _queue[upcoming];
    final incoming = nextTrack == null ? null : _waveforms[nextTrack.id];
    if (outgoing != null && incoming != null) {
      final currentEnd = duration;
      final endEnergy = _audioAnalysis.energy(
        outgoing,
        currentEnd - const Duration(seconds: 10),
        currentEnd,
      );
      final nextEnergy = _audioAnalysis.energy(
        incoming,
        Duration.zero,
        const Duration(seconds: 10),
      );
      final gap = (endEnergy - nextEnergy).abs();
      // Large energy gaps benefit from a shorter, less layered handoff.
      base = gap > .38
          ? 5000
          : gap > .2
          ? 7000
          : 9500;
    }
    return Duration(milliseconds: (base * mixIntensity).round());
  }

  Duration get effectiveTransitionDuration => Duration(
    milliseconds: (transitionDuration.inMilliseconds * (keepSongEnds ? .5 : 1))
        .round(),
  );
  Duration get automaticFadeTrigger => effectiveTransitionDuration;
  bool get hasTempoPair {
    final next = _nextIndex();
    return current?.bpm != null && next != null && _queue[next].bpm != null;
  }

  double get effectiveVolume => volume;

  Future<void> restoreSettings() async {
    final prefs = await SharedPreferences.getInstance();
    volume = prefs.getDouble('audiva_local_volume') ?? .8;
    autoMixEnabled = prefs.getBool('audiva_automix_enabled') ?? false;
    mixMode = prefs.getString('audiva_automix_mode') ?? 'intelligent';
    mixIntensity = prefs.getDouble('audiva_automix_intensity') ?? 1;
    beatmatchingEnabled = prefs.getBool('audiva_beatmatching') ?? false;
    keepSongEnds = prefs.getBool('audiva_keep_ends') ?? false;
    shuffleEnabled = prefs.getBool('audiva_shuffle') ?? false;
    repeatMode =
        prefs.getString('audiva_repeat_mode') ??
        (prefs.getBool('audiva_repeat_queue') == true ? 'queue' : 'off');
    dynamicArtwork = prefs.getBool('audiva_dynamic_artwork') ?? true;
    await _active.setVolume(volume);
    await restoreSession();
    notifyListeners();
  }

  Future<void> restoreSession() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('audiva_local_session');
    if (raw == null || raw.isEmpty) return;
    try {
      final data = jsonDecode(raw) as Map<String, dynamic>;
      final ids =
          (data['queue'] as List?)?.whereType<String>().toList() ??
          const <String>[];
      final tracks = await _library.tracksByIds(ids);
      if (tracks.isEmpty) return;
      _queue = tracks;
      currentIndex = _queue.indexWhere(
        (track) => track.id == data['currentId'],
      );
      if (currentIndex < 0) {
        currentIndex = (data['index'] as int? ?? 0).clamp(0, _queue.length - 1);
      }
      current = _queue[currentIndex];
      _activeSlot = 0;
      await _active.setVolume(volume);
      await _active.setFilePath(current!.path);
      unawaited(_analyzeTrack(current!));
      final savedMs = (data['positionMs'] as num?)?.toInt() ?? 0;
      final maxMs = _active.duration?.inMilliseconds ?? current!.durationMs;
      await _active.seek(
        Duration(milliseconds: savedMs.clamp(0, math.max(0, maxMs - 1000))),
      );
      await _refreshDominantColor(current!);
      await _prepareNext();
    } catch (_) {
      await prefs.remove('audiva_local_session');
    }
  }

  Future<void> _persistSession() async {
    if (current == null || _queue.isEmpty) return;
    _lastSessionWrite = DateTime.now();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        'audiva_local_session',
        jsonEncode({
          'queue': _queue.map((track) => track.id).toList(),
          'currentId': current!.id,
          'index': currentIndex,
          'positionMs': position.inMilliseconds,
        }),
      );
    } catch (_) {}
  }

  Future<void> playTrack(LocalTrack track, List<LocalTrack> tracks) async {
    _fadeTimer?.cancel();
    _mixing = false;
    _queue = List.of(tracks.isEmpty ? [track] : tracks);
    _shuffleNextIndex = null;
    currentIndex = _queue.indexWhere((item) => item.id == track.id);
    if (currentIndex < 0) {
      _queue.insert(0, track);
      currentIndex = 0;
    }
    await Future.wait(_players.map((p) => p.stop()));
    _activeSlot = 0;
    current = _queue[currentIndex];
    _preloadedTrackId = null;
    await _active.setVolume(volume);
    await _active.setFilePath(current!.path);
    unawaited(_analyzeTrack(current!));
    await _refreshDominantColor(current!);
    _lastHistoryWrite = DateTime.now();
    await _active.play();
    await _library.recordPlay(current!);
    _lastHistoryWrite = DateTime.now();
    await _prepareNext();
    await _persistSession();
    notifyListeners();
  }

  Future<void> toggle() async {
    if (playing) {
      await _active.pause();
    } else if (current != null) {
      if (_active.processingState == ProcessingState.completed) {
        await _active.seek(Duration.zero);
      }
      await _active.play();
    }
    _lastHistoryWrite = DateTime.now();
    await _persistSession();
    notifyListeners();
  }

  Future<void> resume() async {
    if (!playing && current != null) await toggle();
  }

  Future<void> pause() async {
    if (playing) await toggle();
  }

  Future<void> seek(Duration value) async {
    await _active.seek(value);
    await _persistSession();
  }

  Future<void> setVolume(double value) async {
    volume = value.clamp(0, 1);
    if (_mixing) {
      final progress = _fadeProgress;
      await _players[_activeSlot].setVolume(volume * (1 - progress));
      await _players[1 - _activeSlot].setVolume(volume * progress);
    } else {
      await _active.setVolume(volume);
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('audiva_local_volume', volume);
    notifyListeners();
  }

  Future<void> setAutoMix({
    bool? enabled,
    String? mode,
    double? intensity,
    bool? beatmatching,
    bool? keepEnds,
  }) async {
    if (enabled != null) autoMixEnabled = enabled;
    if (mode != null) {
      mixMode = mode == 'crossfade' ? 'crossfade' : 'intelligent';
    }
    if (intensity != null) mixIntensity = intensity.clamp(.5, 1.5);
    if (beatmatching != null) beatmatchingEnabled = beatmatching;
    if (keepEnds != null) keepSongEnds = keepEnds;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('audiva_automix_enabled', autoMixEnabled);
    await prefs.setString('audiva_automix_mode', mixMode);
    await prefs.setDouble('audiva_automix_intensity', mixIntensity);
    await prefs.setBool('audiva_beatmatching', beatmatchingEnabled);
    await prefs.setBool('audiva_keep_ends', keepSongEnds);
    notifyListeners();
  }

  Future<void> setDynamicArtwork(bool value) async {
    dynamicArtwork = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('audiva_dynamic_artwork', value);
    if (value && current != null) await _refreshDominantColor(current!);
    notifyListeners();
  }

  Future<void> setShuffle(bool value) async {
    shuffleEnabled = value;
    _shuffleNextIndex = null;
    await _prepareNext(force: true);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('audiva_shuffle', value);
    notifyListeners();
  }

  Future<void> cycleRepeatMode() async {
    repeatMode = switch (repeatMode) {
      'off' => 'track',
      'track' => 'queue',
      _ => 'off',
    };
    _shuffleNextIndex = null;
    await _prepareNext(force: true);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('audiva_repeat_mode', repeatMode);
    notifyListeners();
  }

  Future<void> next() async {
    final index = _nextIndex();
    if (index != null) await _playIndex(index);
  }

  Future<void> previous() async {
    if (position > const Duration(seconds: 3)) {
      await seek(Duration.zero);
      return;
    }
    if (currentIndex > 0) await _playIndex(currentIndex - 1);
  }

  Future<void> forgetTrack(String id) async {
    final index = _queue.indexWhere((track) => track.id == id);
    if (index < 0) return;
    final wasCurrent = current?.id == id;
    _queue.removeAt(index);
    if (index < currentIndex) currentIndex--;
    if (wasCurrent) {
      _fadeTimer?.cancel();
      _mixing = false;
      await Future.wait(_players.map((player) => player.stop()));
      if (_queue.isEmpty) {
        current = null;
        currentIndex = -1;
        await (await SharedPreferences.getInstance()).remove(
          'audiva_local_session',
        );
      } else {
        currentIndex = currentIndex.clamp(0, _queue.length - 1);
        current = _queue[currentIndex];
        _activeSlot = 0;
        await _active.setFilePath(current!.path);
        await _active.setVolume(volume);
        await _refreshDominantColor(current!);
      }
    }
    await _prepareNext(force: true);
    await _persistSession();
    notifyListeners();
  }

  Future<void> stopAndClear() async {
    _fadeTimer?.cancel();
    _mixing = false;
    await Future.wait(_players.map((player) => player.stop()));
    _queue = [];
    current = null;
    currentIndex = -1;
    _preloadedTrackId = null;
    await (await SharedPreferences.getInstance()).remove(
      'audiva_local_session',
    );
    notifyListeners();
  }

  Future<void> mixNow() async {
    if (_mixing || current == null) return;
    final nextIndex = _shuffleNextIndex ?? _nextIndex();
    if (nextIndex == null) return;
    final outgoingSlot = _activeSlot;
    final incomingSlot = 1 - outgoingSlot;
    final incoming = _players[incomingSlot];
    final nextTrack = _queue[nextIndex];
    _fadeTimer?.cancel();
    _mixing = true;
    _fadeProgress = 0;
    try {
      if (_preloadedTrackId != nextTrack.id) {
        await incoming.setFilePath(nextTrack.path);
      }
      final ratio = _beatmatchRate(current!, nextTrack);
      if (ratio != null) await incoming.setSpeed(ratio);
      await incoming.seek(Duration.zero);
      await incoming.setVolume(0);
      final fade = Duration(
        milliseconds: effectiveTransitionDuration.inMilliseconds.clamp(
          1500,
          12000,
        ),
      );
      final incomingWave = _waveforms[nextTrack.id];
      final intro = _audioAnalysis.quietestWindow(
        incomingWave,
        Duration.zero,
        const Duration(seconds: 4),
      );
      final introEnergy = intro == null
          ? 1.0
          : _audioAnalysis.energy(
              incomingWave,
              intro,
              intro + const Duration(milliseconds: 500),
            );
      // Use a quiet intro only when the measured envelope confirms one.
      await incoming.seek(introEnergy < .1 ? intro! : Duration.zero);
      await incoming.play();
      final started = DateTime.now();
      final done = Completer<void>();
      _fadeTimer = Timer.periodic(const Duration(milliseconds: 50), (
        timer,
      ) async {
        final t =
            ((DateTime.now().difference(started).inMicroseconds /
                    fade.inMicroseconds)
                .clamp(0.0, 1.0));
        _fadeProgress = t;
        // Equal-power curves keep the perceived loudness steadier through the overlap.
        await _players[outgoingSlot].setVolume(
          volume * math.cos(t * math.pi / 2),
        );
        await incoming.setVolume(volume * math.sin(t * math.pi / 2));
        if (t >= 1 && !done.isCompleted) {
          timer.cancel();
          done.complete();
        }
        notifyListeners();
      });
      await done.future;
      await _players[outgoingSlot].stop();
      _activeSlot = incomingSlot;
      currentIndex = nextIndex;
      current = nextTrack;
      unawaited(_analyzeTrack(nextTrack));
      _shuffleNextIndex = null;
      await _players[_activeSlot].setSpeed(1);
      await _players[_activeSlot].setVolume(volume);
      await _refreshDominantColor(nextTrack);
      await _library.recordPlay(nextTrack);
      _lastHistoryWrite = DateTime.now();
      _mixing = false;
      _fadeProgress = 0;
      _preloadedTrackId = null;
      await _prepareNext();
      await _persistSession();
      notifyListeners();
    } catch (_) {
      _mixing = false;
      _fadeTimer?.cancel();
      await incoming.stop();
      await _players[outgoingSlot].setVolume(volume);
      notifyListeners();
    }
  }

  double _fadeProgress = 0;
  Future<void> reorderQueue(int oldIndex, int newIndex) async {
    if (oldIndex <= currentIndex ||
        oldIndex >= _queue.length ||
        _queue.length < 2) {
      return;
    }
    newIndex = newIndex.clamp(currentIndex + 1, _queue.length - 1);
    final track = _queue.removeAt(oldIndex);
    _queue.insert(newIndex, track);
    _shuffleNextIndex = null;
    await _prepareNext(force: true);
    notifyListeners();
  }

  Future<void> _playIndex(int index) async {
    if (index < 0 || index >= _queue.length) return;
    _fadeTimer?.cancel();
    _mixing = false;
    await Future.wait(_players.map((p) => p.stop()));
    _activeSlot = 0;
    currentIndex = index;
    _shuffleNextIndex = null;
    current = _queue[index];
    _preloadedTrackId = null;
    await _active.setVolume(volume);
    await _active.setFilePath(current!.path);
    await _refreshDominantColor(current!);
    _lastHistoryWrite = DateTime.now();
    await _active.play();
    await _library.recordPlay(current!);
    _lastHistoryWrite = DateTime.now();
    await _prepareNext();
    await _persistSession();
    notifyListeners();
  }

  Future<void> _advanceAtEnd() async {
    if (repeatMode == 'track' && current != null) {
      await _active.seek(Duration.zero);
      await _active.play();
      return;
    }
    if (currentIndex >= _queue.length - 1 && !repeatQueue) return;
    final nextIndex = _shuffleNextIndex ?? _nextIndex() ?? 0;
    final nextTrack = _queue[nextIndex];
    if (_preloadedTrackId == nextTrack.id) {
      _activeSlot = 1 - _activeSlot;
      currentIndex = nextIndex;
      current = nextTrack;
      _shuffleNextIndex = null;
      await _active.setSpeed(1);
      await _active.setVolume(volume);
      await _refreshDominantColor(nextTrack);
      _preloadedTrackId = null;
      await _library.recordPlay(nextTrack);
      _lastHistoryWrite = DateTime.now();
      await _active.play();
      await _prepareNext();
      await _persistSession();
      notifyListeners();
      return;
    }
    await _playIndex(nextIndex);
  }

  int? _nextIndex() {
    if (repeatMode == 'track' || currentIndex < 0 || _queue.length < 2) {
      return null;
    }
    if (!shuffleEnabled) {
      if (currentIndex + 1 < _queue.length) return currentIndex + 1;
      return repeatQueue ? 0 : null;
    }
    if (_shuffleNextIndex != null && _shuffleNextIndex != currentIndex) {
      return _shuffleNextIndex;
    }
    final candidates = List<int>.generate(
      _queue.length,
      (i) => i,
    ).where((i) => i != currentIndex).toList();
    _shuffleNextIndex = candidates.isEmpty
        ? null
        : candidates[math.Random().nextInt(candidates.length)];
    return _shuffleNextIndex;
  }

  Future<void> _prepareNext({bool force = false}) async {
    final next = _nextIndex();
    if (next == null) {
      _preloadedTrackId = null;
      await _standby.stop();
      return;
    }
    final track = _queue[next];
    if (!force && _preloadedTrackId == track.id) return;
    try {
      await _standby.stop();
      await _standby.setFilePath(track.path);
      await _standby.setVolume(0);
      _preloadedTrackId = track.id;
      unawaited(_analyzeTrack(track));
    } catch (_) {
      _preloadedTrackId = null;
    }
  }

  Future<void> _analyzeTrack(LocalTrack track) async {
    if (_waveforms.containsKey(track.id)) return;
    _waveforms[track.id] = await _audioAnalysis.analyze(track.path, track.id);
  }

  double? _beatmatchRate(LocalTrack from, LocalTrack to) {
    final a = from.bpm, b = to.bpm;
    if (!beatmatchingEnabled || a == null || b == null || a <= 0 || b <= 0) {
      return null;
    }
    final rate = a / b;
    return rate >= .94 && rate <= 1.06 ? rate : null;
  }

  bool _keysCompatible(String a, String b) {
    final pattern = RegExp(
      r'^\s*([A-G])([#b]?)(?:\s*(major|minor|maj|min|m))?\s*$',
      caseSensitive: false,
    );
    final left = pattern.firstMatch(a), right = pattern.firstMatch(b);
    if (left == null || right == null) return false;
    const notes = {'C': 0, 'D': 2, 'E': 4, 'F': 5, 'G': 7, 'A': 9, 'B': 11};
    int pitch(RegExpMatch match) {
      final note = notes[match.group(1)!.toUpperCase()]!;
      final accidental = match.group(2);
      return (note +
              (accidental == '#'
                  ? 1
                  : accidental == 'b'
                  ? 11
                  : 0)) %
          12;
    }

    bool minor(RegExpMatch match) =>
        RegExp(r'min|m', caseSensitive: false).hasMatch(match.group(3) ?? '');
    final distance = (pitch(left) - pitch(right)).abs();
    final circleDistance = math.min(distance, 12 - distance);
    return (pitch(left) == pitch(right) && minor(left) == minor(right)) ||
        circleDistance == 5 ||
        circleDistance == 7 ||
        (circleDistance == 3 && minor(left) != minor(right));
  }

  Future<void> _refreshDominantColor(LocalTrack track) async {
    dominantColor = null;
    notifyListeners();
    if (!dynamicArtwork || track.coverPath == null) return;
    try {
      final bytes = await File(track.coverPath!).readAsBytes();
      final codec = await ui.instantiateImageCodec(
        bytes,
        targetWidth: 18,
        targetHeight: 18,
      );
      final frame = await codec.getNextFrame();
      final data = await frame.image.toByteData(
        format: ui.ImageByteFormat.rawRgba,
      );
      if (data == null) return;
      var r = 0.0, g = 0.0, b = 0.0, count = 0;
      for (var i = 0; i < data.lengthInBytes; i += 4) {
        final cr = data.getUint8(i),
            cg = data.getUint8(i + 1),
            cb = data.getUint8(i + 2);
        final max = math.max(cr, math.max(cg, cb)),
            min = math.min(cr, math.min(cg, cb));
        if (max < 36 || max - min < 16) continue;
        r += cr;
        g += cg;
        b += cb;
        count++;
      }
      if (count == 0) return;
      dominantColor = Color.fromARGB(
        255,
        (r / count).round(),
        (g / count).round(),
        (b / count).round(),
      );
      codec.dispose();
      frame.image.dispose();
      notifyListeners();
    } catch (_) {
      dominantColor = null;
    }
  }

  @override
  void dispose() {
    _fadeTimer?.cancel();
    for (final player in _players) {
      player.dispose();
    }
    super.dispose();
  }
}
