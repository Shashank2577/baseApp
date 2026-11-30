# base_reminders

Local notifications for apps on the base platform: the device schedules them itself, so nothing goes through a server and they work offline (and with "never go online" on). Android, iOS and macOS; on web, Windows and Linux `supported` is false and the app should offer another way (Evolve copies the reminders as text for the calendar).

```dart
final reminders = Reminders.forApp('Evolve');
if (await reminders.enable()) {                       // asks for permission once
  await reminders.replaceGroup('daily', [
    Reminder(at: DateTime(2026, 1, 5, 11), title: 'evolve · 11:00', body: 'What am I avoiding right now?', payload: 'i.avoid'),
  ]);
}
reminders.taps.listen((payload) => ...);              // tapped while running
final opened = await reminders.launchPayload();       // tapped to open the app
```

- **Groups**: each name owns 1000 notification ids; `replaceGroup` cancels the group and schedules the new list, dropping past times. Use one group per kind ("daily", "timer").
- **Repeating**: schedule one-shots for the next few days and top them up when the app opens. Times are absolute instants, so no time-zone database is needed, and a new zone or daylight saving is picked up at the next top-up. iOS holds at most 64 pending notifications per app.
- **Android timing is inexact** (`inexactAllowWhileIdle`): no exact-alarm permission to request, but a reminder can arrive a few minutes late.
- **Version**: held below 23 (which needs `compileSdk = 37`) until the platform's Android Gradle plugin supports SDK 37.
- **Tests**: `Reminders(MemoryReminderBackend())`.

## App setup (once per app)

Android, `android/app/build.gradle.kts`:

```kotlin
compileOptions { isCoreLibraryDesugaringEnabled = true }
dependencies { coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4") }
```

Android, `AndroidManifest.xml`: `<uses-permission android:name="android.permission.RECEIVE_BOOT_COMPLETED"/>` and, inside `<application>`:

```xml
<receiver android:exported="false" android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationReceiver" />
<receiver android:exported="false" android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationBootReceiver">
  <intent-filter>
    <action android:name="android.intent.action.BOOT_COMPLETED"/>
    <action android:name="android.intent.action.MY_PACKAGE_REPLACED"/>
    <action android:name="android.intent.action.QUICKBOOT_POWERON" />
    <action android:name="com.htc.intent.action.QUICKBOOT_POWERON"/>
  </intent-filter>
</receiver>
```

iOS and macOS need nothing more; permission is asked the first time `enable()` runs.
