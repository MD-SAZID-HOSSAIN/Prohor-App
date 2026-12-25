import 'package:flutter_test/flutter_test.dart';
import 'package:prayer_app/data/models.dart';
import 'package:prayer_app/data/settings.dart';
import 'package:prayer_app/services/notification_plan.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

const dhaka = AppSettings(
  locationName: 'Dhaka',
  latitude: 23.7115,
  longitude: 90.4111,
  timeZone: 'Asia/Dhaka',
);

void main() {
  late tz.TZDateTime now;

  setUpAll(() {
    tz_data.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation('Asia/Dhaka'));
  });
  setUp(() => now = tz.TZDateTime(tz.local, 2026, 12, 24, 13));

  List<PlannedNotification> plan({
    AppSettings settings = dhaka,
    List<Reminder> reminders = const [],
    DateTime? testAt,
  }) => planNotifications(
    settings: settings,
    reminders: reminders,
    now: now,
    testAt: testAt,
  );

  Reminder reminder(int id, DateTime at, ReminderRepeat repeat) => Reminder(
    id: id,
    title: 'r$id',
    remindAt: at,
    repeat: repeat,
    notificationId: 1000000000 + id,
  );

  test('covers 30 days of five prayers, skipping those already past', () {
    final planned = plan()
        .where((n) => n.kind != NotificationKind.renew)
        .toList();

    // Today at 13:00 only Asr, Maghrib and Isha are still ahead.
    expect(planned, hasLength(29 * 5 + 3));
    expect(planned.every((n) => n.at.isAfter(now)), isTrue);
    expect(planned.every((n) => n.kind == NotificationKind.adhan), isTrue);
    expect(planned.last.at.day, 22);
    expect(planned.last.at.month, 1);
  });

  test('the ID is YYYYMMDD * 10 + prayer, unique and within 32 bits', () {
    now = tz.TZDateTime(tz.local, 2026, 12, 18, 0, 30);

    final ids = [for (final n in plan()) n.id];

    expect(ids.take(5), [
      202612180,
      202612181,
      202612182,
      202612183,
      202612184,
    ]);
    expect(ids.toSet(), hasLength(ids.length));
    expect(ids.every((id) => id < 2147483647), isTrue);
  });

  test('the title names the prayer and the body gives its time', () {
    final next = plan().first;

    expect(next.title, 'Adhan: Asr');
    expect(next.body, matches(r'^3:\d\d PM$'));
  });

  test('with adhan off every prayer is a silent message', () {
    final planned = plan(settings: dhaka.copyWith(adhanEnabled: false))
        .where((n) => n.kind != NotificationKind.renew);

    expect(
      planned.every((n) => n.kind == NotificationKind.silentPrayer),
      isTrue,
    );
  });

  test('a one-time reminder is planned only if it is still ahead', () {
    final planned = plan(
      reminders: [
        reminder(1, DateTime(2026, 12, 24, 9), ReminderRepeat.none),
        reminder(2, DateTime(2026, 12, 25, 9), ReminderRepeat.none),
      ],
    ).where((n) => n.kind == NotificationKind.reminder);

    expect([for (final n in planned) n.id], [1000000002]);
  });

  test('a repeating reminder moves to its next occurrence', () {
    final planned = plan(
      reminders: [
        reminder(1, DateTime(2026, 12, 1, 9), ReminderRepeat.daily),
        reminder(2, DateTime(2026, 12, 3, 20), ReminderRepeat.weekly),
      ],
    ).where((n) => n.kind == NotificationKind.reminder).toList();

    final daily = planned.singleWhere((n) => n.id == 1000000001);
    final weekly = planned.singleWhere((n) => n.id == 1000000002);
    expect(daily.at, tz.TZDateTime(tz.local, 2026, 12, 25, 9));
    expect(daily.repeat, ReminderRepeat.daily);
    // 3 December 2026 is a Thursday, and so is the 24th.
    expect(weekly.at, tz.TZDateTime(tz.local, 2026, 12, 24, 20));
  });

  test('a pending test adhan is kept until its time has passed', () {
    final soon = now.add(const Duration(minutes: 2));

    final planned = plan(testAt: soon);
    expect(planned.where((n) => n.id == testNotificationId), hasLength(1));
    expect(planned.first.at, soon);

    now = now.add(const Duration(minutes: 3));
    expect(plan(testAt: soon).any((n) => n.id == testNotificationId), isFalse);
  });

  test('asks to be opened before the last planned adhan', () {
    final notices = plan()
        .where((n) => n.kind == NotificationKind.renew)
        .toList();

    // The last day planned is 22 January.
    expect(
      [for (final n in notices) n.at],
      [
        tz.TZDateTime(tz.local, 2027, 1, 19, 10),
        tz.TZDateTime(tz.local, 2027, 1, 22, 10),
      ],
    );
    expect(notices.first.title, 'Open Prohor to keep the adhan on');
    expect(notices.first.body, contains('22 January'));
    expect(notices.map((n) => n.id).toSet(), hasLength(2));
  });

  test('and says prayer messages when adhan is off', () {
    final notice = plan(settings: dhaka.copyWith(adhanEnabled: false))
        .firstWhere((n) => n.kind == NotificationKind.renew);

    expect(notice.title, 'Open Prohor to keep prayer messages on');
  });
}
