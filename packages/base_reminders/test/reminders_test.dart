import 'package:base_reminders/base_reminders.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime(2026, 1, 5, 12);
  Reminder at(int day, int h, [String body = 'b']) => Reminder(at: DateTime(2026, 1, day, h), title: 't', body: body, payload: 'p$day$h');

  test('a group is replaced as a whole, past times dropped, other groups untouched', () async {
    final b = MemoryReminderBackend();
    final r = Reminders(b);
    expect(await r.enable(), isTrue);
    expect(await r.replaceGroup('daily', [at(5, 11), at(5, 13), at(6, 11)], now: now), 2, reason: '11:00 today has passed');
    expect(await r.replaceGroup('timer', [at(5, 14)], now: now), 1);
    expect((await r.pending('daily')).map((p) => p.payload), ['p513', 'p611'], reason: 'in time order');
    expect(await r.replaceGroup('daily', [at(7, 9)], now: now), 1);
    expect((await r.pending('daily')).single.payload, 'p79');
    expect((await r.pending('timer')).single.payload, 'p514');
    await r.cancelGroup('timer');
    expect(await r.pending('timer'), isEmpty);
    expect(await r.pending(), hasLength(1));
  });

  test('group ids are stable, distinct, and in range for Android', () {
    final a = Reminders.groupBase('daily'), c = Reminders.groupBase('timer');
    expect(a, Reminders.groupBase('daily'));
    expect(a, isNot(c));
    expect(a + 999, lessThan(0x7fffffff));
    expect(a, greaterThanOrEqualTo(1000));
  });

  test('taps reach the app; unsupported platforms do nothing', () async {
    final b = MemoryReminderBackend();
    final r = Reminders(b);
    await r.replaceGroup('daily', [at(6, 11)], now: now);
    final tapped = r.taps.first;
    b.tap((await r.pending()).single.id);
    expect(await tapped, 'p611');

    final none = Reminders(MemoryReminderBackend(supported: false));
    expect(await none.enable(), isFalse);
    expect(await none.replaceGroup('daily', [at(6, 11)], now: now), 0);
    expect(await none.pending(), isEmpty);
  });

  test('permission refused is reported', () async {
    expect(await Reminders(MemoryReminderBackend(allow: false)).enable(), isFalse);
  });
}
