/// Local reminders: notifications the device schedules itself (Android, iOS,
/// macOS). Nothing goes through a server, so they work offline and with
/// "never go online" on. Opt in per app, like base_ai_native.
///
/// ```dart
/// final r = Reminders.forApp('Evolve');
/// if (r.supported && await r.enable()) {
///   await r.replaceGroup('daily', [Reminder(at: DateTime(2026, 1, 5, 11), title: 'evolve · 11:00', body: '...')]);
/// }
/// ```
library;

export 'src/reminders.dart';
