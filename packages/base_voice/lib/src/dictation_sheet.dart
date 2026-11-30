import 'dart:async';
import 'dart:io';

import 'package:base_core/base_core.dart';
import 'package:flutter/material.dart';

import 'dictation.dart';
import 'recorder.dart';

/// "speak instead", under a text field: opens the dictation sheet and adds
/// what was said to [controller]. Shows nothing where dictation can't run
/// (web, Windows, Linux, the demo engine).
class DictateLink extends StatelessWidget {
  const DictateLink({super.key, required this.controller, this.dictation});
  final TextEditingController controller;

  /// Defaults to `Dictation.of(BaseScope.of(context))`.
  final Dictation? dictation;

  @override
  Widget build(BuildContext context) {
    final d = dictation ?? Dictation.of(BaseScope.of(context));
    if (!d.possible()) return const SizedBox.shrink();
    return Align(
      alignment: Alignment.centerLeft,
      child: PillButton(
        'speak instead',
        leading: Doodle.mic,
        onPressed: () async {
          final text = await showDictation(context, d);
          if (text == null || text.isEmpty) return;
          final before = controller.text.trimRight();
          controller.text = before.isEmpty ? text : '$before $text';
          controller.selection = TextSelection.collapsed(offset: controller.text.length);
        },
      ),
    );
  }
}

/// Records until "done", then writes it down on the device. Returns the text,
/// or null when cancelled.
Future<String?> showDictation(BuildContext context, Dictation d) =>
    showHandSheet<String>(context, builder: (context) => _DictationSheet(d));

enum _Phase { needsModel, asking, denied, recording, writing, failed }

class _DictationSheet extends StatefulWidget {
  const _DictationSheet(this.d);
  final Dictation d;

  @override
  State<_DictationSheet> createState() => _DictationSheetState();
}

class _DictationSheetState extends State<_DictationSheet> {
  late _Phase _phase = widget.d.ready() ? _Phase.asking : _Phase.needsModel;
  VoiceRecorder? _rec;
  StreamSubscription<double>? _levels;
  Timer? _tick;
  double _level = 0;
  Duration _elapsed = Duration.zero;
  String? _path;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (_phase == _Phase.asking) _start();
  }

  Future<void> _start() async {
    final r = widget.d.newRecorder();
    _rec = r;
    if (!await r.hasPermission()) {
      if (mounted) setState(() => _phase = _Phase.denied);
      return;
    }
    _path = widget.d.tempFile();
    await r.start(_path!);
    _levels = r.levels().listen((v) => mounted ? setState(() => _level = v) : null);
    final started = DateTime.now();
    _tick = Timer.periodic(const Duration(milliseconds: 250), (_) {
      if (!mounted) return;
      setState(() => _elapsed = DateTime.now().difference(started));
      if (_elapsed >= Dictation.maxLength) _done();
    });
    if (mounted) setState(() => _phase = _Phase.recording);
  }

  Future<void> _done() async {
    if (_phase != _Phase.recording) return;
    _tick?.cancel();
    await _levels?.cancel();
    setState(() => _phase = _Phase.writing);
    try {
      final path = await _rec!.stop() ?? _path!;
      final text = await widget.d.transcribe(path);
      _delete(path);
      widget.d.onDone?.call();
      if (mounted) Navigator.pop(context, text);
    } catch (e) {
      _delete(_path);
      if (mounted) {
        setState(() {
          _phase = _Phase.failed;
          _error = '$e';
        });
      }
    }
  }

  void _delete(String? path) {
    if (path == null) return;
    try {
      final f = File(path);
      if (f.existsSync()) f.deleteSync();
    } catch (_) {}
  }

  @override
  void dispose() {
    _tick?.cancel();
    _levels?.cancel();
    if (_phase == _Phase.recording) {
      _rec?.cancel();
      _delete(_path);
    }
    _rec?.dispose();
    super.dispose();
  }

  String get _clock {
    final s = _elapsed.inSeconds;
    return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: Text('speak', style: context.type.title)),
            DoodleIcon(Doodle.mic, size: 30, color: _phase == _Phase.recording ? c.ink : c.pencil, tilt: -8),
          ],
        ),
        const SizedBox(height: SpaceTokens.s),
        ...switch (_phase) {
          _Phase.needsModel => [
            Body(
              'Speech is written down on this device by Voz, the shared speech model. '
              'It is not here yet (about 470 MB, once for every app).',
            ),
            const SizedBox(height: SpaceTokens.l),
            InkButton('get it', onPressed: () => pushPage(context, const ModelsPage())),
          ],
          _Phase.asking => [const Meta('Asking for the microphone…')],
          _Phase.denied => [
            const Body('The microphone is off for this app. Turn it on in the system settings to speak instead of typing.'),
          ],
          _Phase.recording => [
            Text(_clock, style: context.type.display),
            const SizedBox(height: SpaceTokens.s),
            HandProgress(fraction: _level.clamp(0.02, 1.0)),
            const SizedBox(height: SpaceTokens.s),
            const Meta('Listening. The recording stays on this device and is deleted once it is written down.'),
            const SizedBox(height: SpaceTokens.l),
            InkButton('done', trailing: Doodle.tick, onPressed: _done),
          ],
          _Phase.writing => [
            const Meta('Writing it down on this device…'),
            const SizedBox(height: SpaceTokens.s),
            const HandProgress(fraction: null),
          ],
          _Phase.failed => [Body('It could not be written down: $_error')],
        },
        Center(child: HandLink('cancel', onPressed: () => Navigator.pop(context))),
      ],
    );
  }
}
