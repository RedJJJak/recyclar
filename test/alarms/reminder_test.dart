import 'package:flutter_test/flutter_test.dart';
import 'package:recyclar_app/alarms/reminder.dart';
import 'package:recyclar_app/alarms/reminder_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  // Wednesday 9 Dec 2026, 08:00.
  final wed8am = DateTime(2026, 12, 9, 8, 0);

  Reminder make({int hour = 9, int minute = 0, Set<int> days = const {}}) =>
      Reminder(
        id: 'r',
        title: 'Water',
        hour: hour,
        minute: minute,
        days: days,
        anchor: wed8am,
      );

  group('Reminder schedule', () {
    test('one-time reminder rings later the same day', () {
      expect(make().nextRing(), DateTime(2026, 12, 9, 9, 0));
    });

    test('one-time reminder for a passed time rings tomorrow', () {
      expect(make(hour: 7).nextRing(), DateTime(2026, 12, 10, 7, 0));
    });

    test('repeating reminder skips days not picked', () {
      final r = make(hour: 7, days: {DateTime.monday});
      expect(r.nextRing(), DateTime(2026, 12, 14, 7, 0));
    });

    test('same weekday at a passed time rings next week', () {
      final r = make(hour: 7, days: {DateTime.wednesday});
      expect(r.nextRing(), DateTime(2026, 12, 16, 7, 0));
    });

    test('switched off reminder never rings; snooze overrides schedule', () {
      expect(make().copyWith(enabled: false).nextRing(), isNull);
      final snoozed = make().copyWith(snoozedUntil: DateTime(2026, 12, 9, 8, 5));
      expect(snoozed.nextRing(), DateTime(2026, 12, 9, 8, 5));
    });

    test('repeat labels', () {
      expect(make().repeatLabel, 'Once');
      expect(make(days: {1, 2, 3, 4, 5}).repeatLabel, 'Weekdays');
      expect(make(days: {6, 7}).repeatLabel, 'Weekends');
      expect(make(days: {1, 2, 3, 4, 5, 6, 7}).repeatLabel, 'Every day');
      expect(make(days: {5, 1, 3}).repeatLabel, 'Mon, Wed, Fri');
    });

    test('JSON round trip', () {
      final r = make(days: {2, 4})
          .copyWith(note: 'Field B', snoozedUntil: DateTime(2026, 12, 9, 9));
      final back = Reminder.fromJson(r.toJson());
      expect(back.toJson(), r.toJson());
    });
  });

  group('ReminderStore', () {
    late DateTime now;
    late ReminderStore store;

    setUp(() {
      SharedPreferences.setMockInitialValues({});
      now = wed8am;
      store = ReminderStore(clock: () => now);
    });

    test('rings once at its time, then one-time reminder switches off', () {
      final r = store.add(title: 'Harvest', hour: 8, minute: 30);
      now = DateTime(2026, 12, 9, 8, 29);
      expect(store.takeDue(), isEmpty);
      now = DateTime(2026, 12, 9, 8, 30, 3);
      expect(store.takeDue().map((e) => e.id), [r.id]);
      expect(store.takeDue(), isEmpty);
      expect(store.byId(r.id)!.enabled, isFalse);
    });

    test('repeating reminder moves on to the next day', () {
      final r = store.add(
          title: 'Feed', hour: 8, minute: 30, days: {1, 2, 3, 4, 5, 6, 7});
      now = DateTime(2026, 12, 9, 8, 30);
      expect(store.takeDue(), hasLength(1));
      final after = store.byId(r.id)!;
      expect(after.enabled, isTrue);
      expect(after.nextRing(), DateTime(2026, 12, 10, 8, 30));
    });

    test('snooze rings again after 10 minutes, even for one-time', () {
      final r = store.add(title: 'Order', hour: 8, minute: 30);
      now = DateTime(2026, 12, 9, 8, 30);
      store.takeDue();
      store.snooze(r.id);
      now = DateTime(2026, 12, 9, 8, 39);
      expect(store.takeDue(), isEmpty);
      now = DateTime(2026, 12, 9, 8, 40);
      expect(store.takeDue(), hasLength(1));
      expect(store.byId(r.id)!.snoozedUntil, isNull);
    });

    test('alarm missed while app was closed is skipped, not rung late', () {
      final r = store.add(title: 'Water', hour: 8, minute: 30, days: {3});
      now = DateTime(2026, 12, 9, 11, 0);
      expect(store.takeDue(), isEmpty);
      expect(store.byId(r.id)!.nextRing(), DateTime(2026, 12, 16, 8, 30));
    });

    test('reminders persist across loads', () async {
      store.add(title: 'Water', hour: 6, minute: 15, days: {1});
      await Future<void>.delayed(Duration.zero);
      final reloaded = ReminderStore(clock: () => now);
      await reloaded.load();
      expect(reloaded.reminders.single.title, 'Water');
      expect(reloaded.reminders.single.days, {1});
    });
  });
}
