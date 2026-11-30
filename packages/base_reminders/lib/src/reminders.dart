import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

/// One notification at a local time.
class Reminder {
  const Reminder({required this.at, required this.title, required this.body, this.payload});

  /// Local wall-clock time.
  final DateTime at;
  final String title;
  final String body;

  /// Handed back when the person taps it ([Reminders.taps], [Reminders.launchPayload]).
  final String? payload;
}

/// A reminder the system is holding.
class PendingReminder {
  const PendingReminder(this.id, this.title, this.body, this.payload);
  final int id;
  final String? title;
  final String? body;
  final String? payload;
}

/// What talks to the operating system. The plugin on phones and Macs, a
/// memory fake in tests.
abstract class ReminderBackend {
  bool get supported;
  Future<void> init(void Function(String? payload) onTap);
  Future<bool> requestPermission();
  Future<void> schedule(int id, Reminder r);
  Future<void> cancel(int id);
  Future<List<PendingReminder>> pending();
  Future<String?> launchPayload();
}

/// The app's reminders, in named groups ("daily", "timer"). Each group owns
/// a block of 1000 notification ids, so replacing one group never touches
/// another.
class Reminders {
  Reminders(this.backend);

  /// The plugin backend, with [appName] as the Android channel's label.
  factory Reminders.forApp(String appName) => Reminders(PluginReminderBackend(appName));

  final ReminderBackend backend;
  final _taps = StreamController<String?>.broadcast();
  Future<void>? _init;

  /// False on web, Windows and Linux: offer another way (copy to the
  /// calendar) there.
  bool get supported => backend.supported;

  /// Payloads of reminders tapped while the app runs.
  Stream<String?> get taps => _taps.stream;

  Future<void> _ready() => _init ??= backend.init(_taps.add);

  /// Asks for permission to notify (once; the OS remembers). True when allowed.
  Future<bool> enable() async {
    if (!supported) return false;
    await _ready();
    return backend.requestPermission();
  }

  /// The payload of the reminder that opened the app, if one did.
  Future<String?> launchPayload() async {
    if (!supported) return null;
    await _ready();
    return backend.launchPayload();
  }

  /// Ids reserved for [group]: 1000 from a base derived from its name.
  static int groupBase(String group) {
    var h = 0x811c9dc5;
    for (final c in group.codeUnits) {
      h = ((h ^ c) * 0x01000193) & 0x7fffffff;
    }
    return (h % 2000 + 1) * 1000;
  }

  static bool _inGroup(int id, String group) {
    final b = groupBase(group);
    return id >= b && id < b + 1000;
  }

  /// Replaces every reminder of [group] with [items] (times already past are
  /// dropped). Returns how many are now scheduled.
  Future<int> replaceGroup(String group, List<Reminder> items, {DateTime? now}) async {
    if (!supported) return 0;
    await _ready();
    await cancelGroup(group);
    final t = now ?? DateTime.now();
    final future = [for (final r in items) if (r.at.isAfter(t)) r]..sort((a, b) => a.at.compareTo(b.at));
    final base = groupBase(group);
    for (var i = 0; i < future.length && i < 1000; i++) {
      await backend.schedule(base + i, future[i]);
    }
    return future.length.clamp(0, 1000);
  }

  Future<void> cancelGroup(String group) async {
    if (!supported) return;
    await _ready();
    for (final p in await backend.pending()) {
      if (_inGroup(p.id, group)) await backend.cancel(p.id);
    }
  }

  Future<List<PendingReminder>> pending([String? group]) async {
    if (!supported) return const [];
    await _ready();
    final all = await backend.pending();
    return group == null ? all : [for (final p in all) if (_inGroup(p.id, group)) p];
  }
}

/// flutter_local_notifications on Android, iOS and macOS. Times are sent as
/// absolute instants (UTC), so no time-zone database is needed and a change
/// of zone or daylight saving is picked up the next time the app schedules.
class PluginReminderBackend implements ReminderBackend {
  PluginReminderBackend(this.appName);
  final String appName;
  final _plugin = FlutterLocalNotificationsPlugin();

  @override
  bool get supported => !kIsWeb && (Platform.isAndroid || Platform.isIOS || Platform.isMacOS);

  @override
  Future<void> init(void Function(String? payload) onTap) async {
    // Don't ask on start: permission is asked when the person turns reminders on.
    const darwin = DarwinInitializationSettings(requestAlertPermission: false, requestBadgePermission: false, requestSoundPermission: false);
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: darwin,
        macOS: darwin,
      ),
      onDidReceiveNotificationResponse: (r) => onTap(r.payload),
    );
  }

  @override
  Future<bool> requestPermission() async {
    if (Platform.isAndroid) {
      final a = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      return await a?.requestNotificationsPermission() ?? true;
    }
    if (Platform.isIOS) {
      final i = _plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();
      return await i?.requestPermissions(alert: true, sound: true) ?? false;
    }
    final m = _plugin.resolvePlatformSpecificImplementation<MacOSFlutterLocalNotificationsPlugin>();
    return await m?.requestPermissions(alert: true, sound: true) ?? false;
  }

  @override
  Future<void> schedule(int id, Reminder r) => _plugin.zonedSchedule(
    id: id,
    title: r.title,
    body: r.body,
    payload: r.payload,
    scheduledDate: tz.TZDateTime.from(r.at.toUtc(), tz.UTC),
    notificationDetails: NotificationDetails(
      android: AndroidNotificationDetails(
        'reminders',
        '$appName reminders',
        channelDescription: 'Reminders you turned on in $appName.',
        importance: Importance.high,
        priority: Priority.high,
        styleInformation: BigTextStyleInformation(r.body),
      ),
      iOS: const DarwinNotificationDetails(),
      macOS: const DarwinNotificationDetails(),
    ),
    // Inexact: no exact-alarm permission to ask for; Android may shift a
    // reminder by a few minutes to save battery.
    androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
  );

  @override
  Future<void> cancel(int id) => _plugin.cancel(id: id);

  @override
  Future<List<PendingReminder>> pending() async => [
    for (final p in await _plugin.pendingNotificationRequests()) PendingReminder(p.id, p.title, p.body, p.payload),
  ];

  @override
  Future<String?> launchPayload() async {
    final d = await _plugin.getNotificationAppLaunchDetails();
    return d?.didNotificationLaunchApp == true ? d!.notificationResponse?.payload : null;
  }
}

/// Keeps reminders in memory, for tests and previews.
class MemoryReminderBackend implements ReminderBackend {
  MemoryReminderBackend({this.supported = true, this.allow = true});

  @override
  final bool supported;

  /// What the permission prompt answers.
  bool allow;
  final scheduled = <int, Reminder>{};
  void Function(String? payload)? _onTap;

  /// Simulates the person tapping reminder [id].
  void tap(int id) => _onTap?.call(scheduled[id]?.payload);

  @override
  Future<void> init(void Function(String? payload) onTap) async => _onTap = onTap;

  @override
  Future<bool> requestPermission() async => allow;

  @override
  Future<void> schedule(int id, Reminder r) async => scheduled[id] = r;

  @override
  Future<void> cancel(int id) async => scheduled.remove(id);

  @override
  Future<List<PendingReminder>> pending() async => [
    for (final e in scheduled.entries) PendingReminder(e.key, e.value.title, e.value.body, e.value.payload),
  ];

  @override
  Future<String?> launchPayload() async => null;
}
