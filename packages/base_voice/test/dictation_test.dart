import 'dart:async';
import 'dart:io';

import 'package:base_core/base_core.dart';
import 'package:base_voice/base_voice.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class FakeRecorder implements VoiceRecorder {
  FakeRecorder({this.allow = true});
  final bool allow;
  final levelsCtl = StreamController<double>.broadcast();
  String? path;
  bool cancelled = false;

  @override
  Future<bool> hasPermission() async => allow;
  @override
  Future<void> start(String p) async {
    path = p;
    File(p).writeAsBytesSync([0, 1, 2]);
  }

  @override
  Future<String?> stop() async => path;
  @override
  Future<void> cancel() async => cancelled = true;
  @override
  Stream<double> levels() => levelsCtl.stream;
  @override
  void dispose() {}
}

void main() {
  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('voice-'));
  tearDown(() => dir.deleteSync(recursive: true));

  Dictation make({bool ready = true, FakeRecorder? rec, Future<String> Function(String)? transcribe, void Function()? onDone}) {
    final r = rec ?? FakeRecorder();
    return Dictation(
      possible: () => true,
      ready: () => ready,
      transcribe: transcribe ?? (p) async => 'I keep putting it off.',
      newRecorder: () => r,
      tempFile: () => '${dir.path}/d.wav',
      onDone: onDone,
    );
  }

  Widget host(Dictation d, TextEditingController c) => MaterialApp(
    theme: BaseTheme.build(brightness: Brightness.light),
    home: Scaffold(body: DictateLink(controller: c, dictation: d)),
  );

  Future<void> settle(WidgetTester t) async {
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('speak, done: the words are added to the field and the recording deleted', (t) async {
    final c = TextEditingController(text: 'Tired.');
    var done = 0;
    final rec = FakeRecorder();
    await t.pumpWidget(host(make(rec: rec, onDone: () => done++), c));
    await t.tap(find.text('speak instead'));
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await settle(t);
    expect(find.text('done'), findsOneWidget);
    expect(File('${dir.path}/d.wav').existsSync(), isTrue);
    await t.tap(find.text('done'));
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await settle(t);
    expect(c.text, 'Tired. I keep putting it off.');
    expect(done, 1);
    expect(File('${dir.path}/d.wav').existsSync(), isFalse, reason: 'audio never stays');
  });

  testWidgets('no model yet: says so and offers it; no microphone asked', (t) async {
    final rec = FakeRecorder();
    await t.pumpWidget(host(make(ready: false, rec: rec), TextEditingController()));
    await t.tap(find.text('speak instead'));
    await settle(t);
    expect(find.textContaining('470 MB'), findsOneWidget);
    expect(rec.path, isNull);
  });

  testWidgets('microphone refused: says how to turn it on', (t) async {
    await t.pumpWidget(host(make(rec: FakeRecorder(allow: false)), TextEditingController()));
    await t.tap(find.text('speak instead'));
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await settle(t);
    expect(find.textContaining('microphone is off'), findsOneWidget);
  });

  testWidgets('hidden where dictation cannot run', (t) async {
    final d = Dictation(
      possible: () => false,
      ready: () => true,
      transcribe: (p) async => '',
      newRecorder: FakeRecorder.new,
      tempFile: () => '',
    );
    await t.pumpWidget(host(d, TextEditingController()));
    expect(find.text('speak instead'), findsNothing);
  });

  test('the demo engine never transcribes', () async {
    final models = Directory.systemTemp.createTempSync('voice-models-');
    addTearDown(() => models.deleteSync(recursive: true));
    final s = await BaseServices.create(
      const BaseAppConfig(appId: 'com.test.voice', name: 'Voice', tagline: 't', tabs: []),
      store: MemoryJsonStore(),
      modelsRoot: models.path,
      useNativeLocation: false,
      ai: AiRuntime.demo(),
    );
    expect(Dictation.of(s).possible(), isFalse);
  });
}
