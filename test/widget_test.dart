import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recyclar_app/alarms/reminder_store.dart';
import 'package:recyclar_app/alarms/ringing_screen.dart';
import 'package:recyclar_app/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('add a reminder from the alarm tab', (tester) async {
    final store = ReminderStore();
    await tester.pumpWidget(SustainabilityApp(store: store));

    await tester.tap(find.byIcon(Icons.alarm));
    await tester.pumpAndSettle();
    expect(find.text('No reminders yet'), findsOneWidget);

    await tester.tap(find.byTooltip('Add reminder'));
    await tester.pumpAndSettle();
    await tester.enterText(
        find.byKey(const Key('title-field')), 'Water tomato beds');
    await tester.tap(find.text('Mon'));
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(find.text('Water tomato beds'), findsOneWidget);
    expect(store.reminders.single.days, {DateTime.monday});

    // Switch it off from the list.
    await tester.tap(find.byType(Switch));
    await tester.pump();
    expect(store.reminders.single.enabled, isFalse);
  });

  testWidgets('due reminder opens the ringing screen; snooze reschedules',
      (tester) async {
    var now = DateTime(2026, 12, 9, 8, 0);
    final store = ReminderStore(clock: () => now);
    final r = store.add(title: 'Harvest maize', hour: 8, minute: 1);
    await tester.pumpWidget(SustainabilityApp(store: store));

    now = DateTime(2026, 12, 9, 8, 1);
    await tester.pump(const Duration(seconds: 6));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(RingingScreen), findsOneWidget);
    expect(find.text('Harvest maize'), findsOneWidget);

    await tester.tap(find.textContaining('Snooze'));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(RingingScreen), findsNothing);
    expect(store.byId(r.id)!.snoozedUntil, DateTime(2026, 12, 9, 8, 11));
  });
}
