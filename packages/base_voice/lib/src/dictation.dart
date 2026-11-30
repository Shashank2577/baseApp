import 'dart:io';

import 'package:base_core/base_core.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

import 'recorder.dart';

/// Speech to text on the device. [Dictation.of] wires it to the app's
/// services: the recording goes to the app's files folder, the shared speech
/// model writes it down, and the recording is deleted straight after.
class Dictation {
  Dictation({
    required this.possible,
    required this.ready,
    required this.transcribe,
    required this.newRecorder,
    required this.tempFile,
    this.onDone,
  });

  /// The speech model every app shares (about 470 MB, once per device).
  static const model = 'desertant.voz';

  /// Add to the app's `ledgerEntries` to list dictations on the privacy page.
  static const ledger = LedgerEntry('voice.dictations', 'wrote down 1 dictation', 'wrote down %d dictations');

  /// Tests replace this.
  static VoiceRecorder Function() recorderFactory = PluginVoiceRecorder.new;

  factory Dictation.of(BaseServices s) {
    final here = kIsWeb
        ? 'web'
        : Platform.isAndroid
        ? 'android'
        : Platform.isIOS
        ? 'ios'
        : Platform.isMacOS
        ? 'macos'
        : Platform.operatingSystem;
    return Dictation(
      // The scripted demo engine can't hear: never pretend to transcribe.
      possible: () => !s.ai.isDemo && s.store.filesDir != null && s.models.spec(model).runsOn(here),
      ready: () => s.models.isReady(model),
      transcribe: (path) async {
        final r = await s.ai.specialists.run(model, 'run', {'audioPath': path});
        if (r['error'] != null) throw StateError('${r['error']}');
        return (r['text'] as String? ?? '').trim();
      },
      newRecorder: () => recorderFactory(),
      tempFile: () => p.join(s.store.filesDir!, 'dictation-${DateTime.now().microsecondsSinceEpoch}.wav'),
      onDone: () => s.ledger.add(ledger),
    );
  }

  /// A real speech engine on a platform the model runs on.
  final bool Function() possible;

  /// The model is on this device.
  final bool Function() ready;
  final Future<String> Function(String path) transcribe;
  final VoiceRecorder Function() newRecorder;
  final String Function() tempFile;
  final VoidCallback? onDone;

  /// Longest single dictation.
  static const maxLength = Duration(minutes: 3);
}
