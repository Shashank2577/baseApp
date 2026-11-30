import 'dart:async';

import 'package:record/record.dart';

/// The microphone, behind an interface so tests can stand in for it.
abstract class VoiceRecorder {
  Future<bool> hasPermission();

  /// Starts writing a 16 kHz mono WAV file at [path] (what the speech model reads best).
  Future<void> start(String path);

  /// Stops and returns the file's path.
  Future<String?> stop();
  Future<void> cancel();

  /// Loudness 0..1, a few times a second, while recording.
  Stream<double> levels();
  void dispose();
}

/// [VoiceRecorder] on the `record` plugin (Android, iOS, macOS, Windows, Linux).
class PluginVoiceRecorder implements VoiceRecorder {
  final _r = AudioRecorder();

  @override
  Future<bool> hasPermission() => _r.hasPermission();

  @override
  Future<void> start(String path) =>
      _r.start(const RecordConfig(encoder: AudioEncoder.wav, sampleRate: 16000, numChannels: 1), path: path);

  @override
  Future<String?> stop() => _r.stop();

  @override
  Future<void> cancel() => _r.cancel();

  @override
  Stream<double> levels() => _r
      .onAmplitudeChanged(const Duration(milliseconds: 150))
      .map((a) => ((a.current + 50) / 50).clamp(0.0, 1.0).toDouble());

  @override
  void dispose() => unawaited(_r.dispose());
}
