# base_voice

Dictation for apps on the base platform: speak instead of typing, and the words are written down **on the device** by the shared speech model (Desert Ant **Voz**, about 470 MB, downloaded once for every app). The recording goes to the app's files folder and is deleted as soon as it is written down.

```dart
HandField(controller: _answer, ...),
DictateLink(controller: _answer),   // "speak instead"; hidden where dictation can't run
```

- Runs where `base_ai_native` has real engines and Voz runs: **Android, iOS, macOS**. On web, Windows, Linux and with the demo engine, `DictateLink` shows nothing; the scripted engine never pretends to hear.
- No model yet: the sheet says so and opens the models page. No microphone permission: it says how to turn it on.
- Add `Dictation.ledger` to the app's `ledgerEntries` to list dictations on the privacy page, and `Dictation.model` (`desertant.voz`) to its `optionalModels`.
- Tests: pass a `Dictation(...)` with a fake `VoiceRecorder` and transcriber (see `test/dictation_test.dart`).
- Burrow records talks with its own `TalkRecorder` (same `record` settings); it can move onto `VoiceRecorder`.

## App setup (once per app)

- Android `AndroidManifest.xml`: `<uses-permission android:name="android.permission.RECORD_AUDIO"/>`
- iOS `Info.plist`: `NSMicrophoneUsageDescription` ("Speak your answers instead of typing. The recording stays on this device.")
- macOS: the same `Info.plist` key, and `com.apple.security.device.audio-input` in both entitlements files.
