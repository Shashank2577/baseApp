/// Dictation: speak instead of typing, written down on the device by the
/// shared speech model (Desert Ant Voz, through base_ai_native). Opt in per
/// app; the app needs the microphone permission strings (see README.md).
///
/// ```dart
/// DictateLink(controller: _answer)   // under a HandField; hidden where dictation can't run
/// ```
library;

export 'src/dictation.dart';
export 'src/dictation_sheet.dart';
export 'src/recorder.dart';
