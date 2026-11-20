import 'dart:io';
import 'dart:math' as math;

import 'package:just_waveform/just_waveform.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Local peak-envelope analysis. It measures signal energy only; it does not
/// claim to identify vocals, key, BPM, or song structure.
class AudioAnalysisService {
  Future<Waveform?> analyze(String audioPath, String trackId) async {
    final audio = File(audioPath);
    if (!await audio.exists()) return null;
    final fileStat = await audio.stat();
    final version =
        '${fileStat.size}_${fileStat.modified.millisecondsSinceEpoch}';
    final dir = Directory(
      p.join((await getApplicationSupportDirectory()).path, 'analysis'),
    );
    await dir.create(recursive: true);
    final waveFile = File(
      p.join(
        dir.path,
        '${trackId.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_')}_$version.wave',
      ),
    );
    try {
      if (await waveFile.exists() && await waveFile.length() > 20) {
        return await JustWaveform.parse(waveFile);
      }
      final stream = JustWaveform.extract(
        audioInFile: audio,
        waveOutFile: waveFile,
        zoom: const WaveformZoom.pixelsPerSecond(20),
      );
      return await stream
          .firstWhere((progress) => progress.waveform != null)
          .then((progress) => progress.waveform)
          .timeout(const Duration(minutes: 2));
    } catch (_) {
      return null;
    }
  }

  /// Mean absolute peak envelope over a time window, normalized to 0..1.
  double energy(Waveform? wave, Duration start, Duration end) {
    if (wave == null || wave.length == 0 || wave.sampleRate == 0) return .5;
    final first = wave.positionToPixel(start).floor().clamp(0, wave.length - 1);
    final last = wave.positionToPixel(end).ceil().clamp(first + 1, wave.length);
    var total = 0.0;
    var count = 0;
    for (var i = first; i < last; i++) {
      total += math.max(wave.getPixelMax(i).abs(), wave.getPixelMin(i).abs());
      count++;
    }
    final maxSample = wave.flags == 0 ? 32768.0 : 128.0;
    return count == 0 ? .5 : (total / count / maxSample).clamp(0.0, 1.0);
  }

  /// Finds the lowest-energy half-second window in a bounded range.
  Duration? quietestWindow(Waveform? wave, Duration start, Duration end) {
    if (wave == null || end <= start) return null;
    const step = Duration(milliseconds: 250);
    const window = Duration(milliseconds: 500);
    var best = start;
    var bestEnergy = double.infinity;
    for (var at = start; at + window <= end; at += step) {
      final score = energy(wave, at, at + window);
      if (score < bestEnergy) {
        bestEnergy = score;
        best = at;
      }
    }
    return best;
  }
}
