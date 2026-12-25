import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:prayer_app/data/models.dart';
import 'package:prayer_app/data/reminder_repository.dart';
import 'package:prayer_app/services/notification_plan.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import 'home_screen_test.dart' show dhakaTime;
import 'pump_app.dart';
import 'services/fake_gateway.dart';
import 'services/next_prayer_test.dart' show dhaka;

const firstId = ReminderRepository.notificationIdBase + 1;

Finder dialogButton(String label) =>
    find.descendant(of: find.byType(AlertDialog), matching: find.text(label));

Future<void> tapAndSettle(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<(TestApp, FakeGateway)> pumpReminders(WidgetTester tester) async {
  final gateway = FakeGateway();
  final app = await pumpApp(
    tester,
    settings: dhaka,
    gateway: gateway,
    now: () => dhakaTime(10),
  );
  await openTab(tester, 'Reminders');
  return (app, gateway);
}

/// Opens the form and types a title; the time is left at 11:00 today.
Future<void> startReminder(WidgetTester tester, String title) async {
  await tapAndSettle(tester, find.byTooltip('Add reminder'));
  await tester.enterText(find.byType(TextField), title);
}

void main() {
  setUpAll(() {
    tz_data.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation('Asia/Dhaka'));
  });

  testWidgets('a one-time reminder is added and scheduled', (tester) async {
    final (_, gateway) = await pumpReminders(tester);
    expect(find.text('No reminders yet'), findsOneWidget);

    await startReminder(tester, 'Pay bill');
    await tapAndSettle(tester, dialogButton('Save'));

    expect(find.text('Pay bill'), findsOneWidget);
    expect(find.text('Once, Fri 25 Dec at 11:00 AM'), findsOneWidget);
    final planned = gateway.pending[firstId]!;
    expect(planned.kind, NotificationKind.reminder);
    expect(planned.repeat, ReminderRepeat.none);
  });

  testWidgets('the date can be picked', (tester) async {
    await pumpReminders(tester);
    await startReminder(tester, 'Pay bill');

    await tapAndSettle(tester, find.byKey(const Key('date')));
    await tapAndSettle(tester, find.text('26'));
    await tapAndSettle(tester, find.text('OK'));
    await tapAndSettle(tester, find.byKey(const Key('time')));
    await tapAndSettle(tester, find.text('OK'));
    await tapAndSettle(tester, dialogButton('Save'));

    expect(find.text('Once, Sat 26 Dec at 11:00 AM'), findsOneWidget);
  });

  testWidgets('a daily reminder repeats', (tester) async {
    final (_, gateway) = await pumpReminders(tester);
    await startReminder(tester, 'Adhkar');

    await tapAndSettle(tester, find.text('Daily'));
    expect(find.byKey(const Key('date')), findsNothing);
    await tapAndSettle(tester, dialogButton('Save'));

    expect(find.text('Every day at 11:00 AM'), findsOneWidget);
    expect(gateway.pending[firstId]!.repeat, ReminderRepeat.daily);
  });

  testWidgets('a weekly reminder is on the chosen day', (tester) async {
    final (_, gateway) = await pumpReminders(tester);
    await startReminder(tester, 'Fast');

    await tapAndSettle(tester, find.text('Weekly'));
    await tapAndSettle(tester, find.text('Mon'));
    await tapAndSettle(tester, dialogButton('Save'));

    expect(find.text('Every Monday at 11:00 AM'), findsOneWidget);
    final planned = gateway.pending[firstId]!;
    expect(planned.repeat, ReminderRepeat.weekly);
    expect(planned.at.weekday, DateTime.monday);
  });

  testWidgets('a title is needed', (tester) async {
    final (app, _) = await pumpReminders(tester);
    await startReminder(tester, '   ');

    await tapAndSettle(tester, dialogButton('Save'));

    expect(find.text('Enter a title'), findsOneWidget);
    expect(await app.db.query('reminders'), isEmpty);
  });

  testWidgets('a passed reminder needs a new time', (tester) async {
    final db = await openWidgetTestDb();
    await ReminderRepository(db)
        .add(title: 'Old', remindAt: DateTime(2026, 12, 24, 9));
    await pumpApp(tester, settings: dhaka, db: db, now: () => dhakaTime(10));
    await openTab(tester, 'Reminders');
    expect(find.text('Passed, Thu 24 Dec at 9:00 AM'), findsOneWidget);

    await tapAndSettle(tester, find.text('Old'));
    await tapAndSettle(tester, dialogButton('Save'));

    expect(find.text('Pick a time in the future'), findsOneWidget);
  });

  testWidgets('editing reschedules', (tester) async {
    final (_, gateway) = await pumpReminders(tester);
    await startReminder(tester, 'Old name');
    await tapAndSettle(tester, dialogButton('Save'));

    await tapAndSettle(tester, find.text('Old name'));
    await tester.enterText(find.byType(TextField), 'New name');
    await tapAndSettle(tester, dialogButton('Save'));

    expect(find.text('New name'), findsOneWidget);
    expect(gateway.pending[firstId]!.title, 'New name');
  });

  testWidgets('delete asks first and cancels the alarm', (tester) async {
    final (_, gateway) = await pumpReminders(tester);
    await startReminder(tester, 'Gone soon');
    await tapAndSettle(tester, dialogButton('Save'));

    await tapAndSettle(tester, find.byTooltip('Delete Gone soon'));
    await tapAndSettle(tester, dialogButton('Delete'));

    expect(find.text('Gone soon'), findsNothing);
    expect(gateway.pending, isNot(contains(firstId)));
  });

  testWidgets('Home shows the soonest reminder', (tester) async {
    final db = await openWidgetTestDb();
    final repo = ReminderRepository(db);
    await repo.add(title: 'passed', remindAt: DateTime(2026, 12, 24, 9));
    await repo.add(title: 'later', remindAt: DateTime(2026, 12, 27, 9));
    await repo.add(
      title: 'soonest',
      remindAt: DateTime(2026, 12, 1, 20),
      repeat: ReminderRepeat.daily,
    );

    await pumpApp(tester, settings: dhaka, db: db, now: () => dhakaTime(10));

    expect(find.text('soonest'), findsOneWidget);
    expect(find.text('Reminder, Fri 25 Dec at 8:00 PM'), findsOneWidget);
    expect(find.text('later'), findsNothing);
    expect(find.text('passed'), findsNothing);
  });

  testWidgets('Home says when there is no reminder', (tester) async {
    await pumpApp(tester, settings: dhaka, now: () => dhakaTime(10));

    expect(find.text('No upcoming reminders'), findsOneWidget);
  });
}
