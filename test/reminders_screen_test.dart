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
import 'sheet_actions.dart';

const firstId = ReminderRepository.notificationIdBase + 1;

/// Friday 25 December 2026, 10:00 unless said otherwise.
Future<(TestApp, FakeGateway)> pumpReminders(
  WidgetTester tester, {
  int hour = 10,
  int minute = 0,
  Future<void> Function(ReminderRepository repo)? before,
}) async {
  final gateway = FakeGateway();
  final db = await openWidgetTestDb();
  await before?.call(ReminderRepository(db));
  final app = await pumpApp(
    tester,
    settings: dhaka,
    db: db,
    gateway: gateway,
    now: () => dhakaTime(hour, minute),
  );
  await openTab(tester, 'Reminders');
  return (app, gateway);
}

/// Opens the form and types a title; the time is left at 11:00 today.
Future<void> startReminder(WidgetTester tester, String title) async {
  await tapAndSettle(tester, find.byTooltip('Add reminder'));
  await tester.enterText(find.byKey(const Key('reminder-title')), title);
  // Let the field bring its cursor into view before anything scrolls.
  await tester.pumpAndSettle();
}

Future<void> save(WidgetTester tester) => press(tester, 'Save reminder');

void main() {
  setUpAll(() {
    tz_data.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation('Asia/Dhaka'));
  });

  testWidgets('a one-time reminder is added and scheduled', (tester) async {
    final (_, gateway) = await pumpReminders(tester);
    expect(find.text('No reminders yet'), findsOneWidget);

    await startReminder(tester, 'Pay bill');
    await save(tester);

    expect(inPart('next-reminder', 'Pay bill'), findsOneWidget);
    expect(inPart('next-reminder', '11:00 AM, once'), findsOneWidget);
    expect(inPart('next-reminder', 'in 1h'), findsOneWidget);
    expect(inPart('your-day', 'Pay bill'), findsOneWidget);
    expect(inPart('your-day', 'Once'), findsOneWidget);
    final planned = gateway.pending[firstId]!;
    expect(planned.kind, NotificationKind.reminder);
    expect(planned.repeat, ReminderRepeat.none);
  });

  testWidgets('the day shows reminders between the prayers', (tester) async {
    await pumpReminders(
      tester,
      hour: 14,
      minute: 48,
      before: (repo) async {
        await repo.add(
          title: 'Adhkar',
          remindAt: DateTime(2026, 12, 20, 7, 30),
          repeat: ReminderRepeat.daily,
        );
        await repo.add(title: 'Parcel', remindAt: DateTime(2026, 12, 25, 17));
      },
    );

    const order = [
      'Fajr',
      'Adhkar',
      'Dhuhr',
      'Now',
      'Asr',
      'Parcel',
      'Maghrib',
      'Isha',
    ];
    final places = [
      for (final text in order) tester.getTopLeft(inPart('your-day', text)).dy,
    ];
    expect(places, [...places]..sort());
    expect(inPart('your-day', 'Every day, earlier today'), findsOneWidget);
    expect(inPart('next-reminder', 'Parcel'), findsOneWidget);
    expect(inPart('next-reminder', 'in 2h 12m'), findsOneWidget);
  });

  testWidgets('a later date is picked and listed as coming up', (tester) async {
    await pumpReminders(tester);
    await startReminder(tester, 'Pay bill');

    await tapAndSettle(tester, find.byKey(const Key('date')));
    await tapAndSettle(tester, find.text('26'));
    await tapAndSettle(tester, find.text('OK'));
    await tapAndSettle(tester, find.byKey(const Key('time')));
    await tapAndSettle(tester, find.text('OK'));
    await save(tester);

    expect(inPart('coming-up', 'Pay bill'), findsOneWidget);
    expect(inPart('coming-up', '26'), findsOneWidget);
    expect(inPart('coming-up', 'DEC'), findsOneWidget);
    expect(inPart('coming-up', '11:00 AM, once'), findsOneWidget);
    expect(inPart('your-day', 'Pay bill'), findsNothing);
  });

  testWidgets('a daily reminder repeats', (tester) async {
    final (_, gateway) = await pumpReminders(tester);
    await startReminder(tester, 'Adhkar');

    await tapAndSettle(tester, find.text('Every day'));
    expect(find.byKey(const Key('date')), findsNothing);
    expect(inSheet('Every day, first today'), findsOneWidget);
    await save(tester);

    expect(inPart('your-day', 'Every day'), findsOneWidget);
    expect(gateway.pending[firstId]!.repeat, ReminderRepeat.daily);
  });

  testWidgets('a weekly reminder is on the chosen day', (tester) async {
    final (_, gateway) = await pumpReminders(tester);
    await startReminder(tester, 'Fast');

    await tapAndSettle(tester, find.text('Weekly'));
    await tapAndSettle(tester, find.byKey(const Key('weekday-1')));
    expect(inSheet('Every Monday, first on 28 December'), findsOneWidget);
    await save(tester);

    expect(inPart('coming-up', '11:00 AM, every Monday'), findsOneWidget);
    final planned = gateway.pending[firstId]!;
    expect(planned.repeat, ReminderRepeat.weekly);
    expect(planned.at.weekday, DateTime.monday);
  });

  testWidgets('a quick time sets it in one tap', (tester) async {
    final (_, gateway) = await pumpReminders(tester);
    await startReminder(tester, 'After prayer');

    await tapAndSettle(tester, chip('After Asr'));
    await save(tester);

    final at = gateway.pending[firstId]!.at;
    expect((at.hour, at.minute), (15, 53));
  });

  testWidgets('a title is needed', (tester) async {
    final (app, _) = await pumpReminders(tester);
    await startReminder(tester, '   ');

    await save(tester);

    expect(find.text('Enter a title'), findsOneWidget);
    expect(await app.db.query('reminders'), isEmpty);
  });

  testWidgets('a passed reminder needs a new time', (tester) async {
    await pumpReminders(
      tester,
      before: (repo) =>
          repo.add(title: 'Old', remindAt: DateTime(2026, 12, 24, 9)),
    );
    expect(inPart('passed', 'Thu 24 Dec, 9:00 AM'), findsOneWidget);
    expect(find.byKey(const Key('next-reminder')), findsNothing);

    await tapAndSettle(tester, find.text('Old'));
    await save(tester);

    expect(find.text('Pick a time in the future'), findsOneWidget);
  });

  testWidgets('editing reschedules', (tester) async {
    final (_, gateway) = await pumpReminders(tester);
    await startReminder(tester, 'Old name');
    await save(tester);

    await tapAndSettle(tester, inPart('your-day', 'Old name'));
    await tester.enterText(find.byKey(const Key('reminder-title')), 'New name');
    await save(tester);

    expect(inPart('your-day', 'New name'), findsOneWidget);
    expect(gateway.pending[firstId]!.title, 'New name');
  });

  testWidgets('delete asks first and cancels the alarm', (tester) async {
    final (_, gateway) = await pumpReminders(tester);
    await startReminder(tester, 'Gone soon');
    await save(tester);

    await tapAndSettle(tester, inPart('your-day', 'Gone soon'));
    await press(tester, 'Delete reminder');
    await tapAndSettle(tester, inDialog('Delete'));

    expect(find.text('Gone soon'), findsNothing);
    expect(gateway.pending, isNot(contains(firstId)));
  });

  testWidgets('the form fits a small phone', (tester) async {
    await pumpReminders(
      tester,
      before: (repo) => repo.add(
        title: 'A reminder with a long title that must wrap onto more lines',
        remindAt: DateTime(2026, 12, 25, 23),
      ),
    );
    tester.view.physicalSize = const Size(640, 1280);
    await tester.pumpAndSettle();

    await startReminder(tester, 'Small');
    await press(tester, 'Weekly');

    expect(find.byKey(const Key('weekday-5')), findsOneWidget);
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

  testWidgets('a quick time moves a weekly reminder to that day', (
    tester,
  ) async {
    final (app, _) = await pumpReminders(tester);
    await startReminder(tester, 'Call');
    await press(tester, 'Weekly');
    await press(tester, 'Tomorrow');

    expect(find.text('Every Saturday, first on 26 December'), findsOneWidget);
    await save(tester);
    expect(
      (await app.db.query('reminders')).single['remind_at'],
      '2026-12-26T09:00:00.000',
    );
  });

  testWidgets('a repeating one switched to once takes its next time', (
    tester,
  ) async {
    final (app, _) = await pumpReminders(
      tester,
      before: (repo) => repo.add(
        title: 'call',
        remindAt: DateTime(2026, 12, 18, 20),
        repeat: ReminderRepeat.daily,
      ),
    );
    await tapAndSettle(tester, find.text('call').first);

    await press(tester, 'Once');
    await save(tester);

    final row = (await app.db.query('reminders')).single;
    expect(
      (row['repeat'], row['remind_at']),
      ('none', '2026-12-25T20:00:00.000'),
    );
  });
}
