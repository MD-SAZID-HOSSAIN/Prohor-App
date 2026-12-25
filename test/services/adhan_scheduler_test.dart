import 'package:flutter_test/flutter_test.dart';
import 'package:prayer_app/data/settings.dart';
import 'package:prayer_app/services/adhan_scheduler.dart';
import 'package:prayer_app/services/notification_gateway.dart';
import 'package:prayer_app/services/notification_plan.dart';
import 'package:prayer_app/services/prayer_times.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../data/test_prefs.dart';
import 'fake_gateway.dart';

const dhaka = AppSettings(
  locationName: 'Dhaka',
  latitude: 23.7115,
  longitude: 90.4111,
  timeZone: 'Asia/Dhaka',
);

void main() {
  late FakeGateway gateway;
  late SettingsStore store;
  late AdhanScheduler scheduler;
  late DateTime clock;

  setUpAll(() {
    tz_data.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation('Asia/Dhaka'));
  });

  setUp(() async {
    clock = tz.TZDateTime(tz.local, 2026, 12, 24, 13);
    gateway = FakeGateway();
    store = await openTestStore();
    await store.save(dhaka);
    scheduler = AdhanScheduler(
      gateway: gateway,
      store: store,
      loadReminders: () async => [],
      now: () => clock,
    );
  });

  Iterable<PlannedNotification> adhans() =>
      gateway.pending.values.where((n) => n.kind == NotificationKind.adhan);

  test('rebuilding many times at once leaves no duplicates', () async {
    await Future.wait([for (var i = 0; i < 10; i++) scheduler.rebuild()]);

    expect(adhans(), hasLength(29 * 5 + 3));
    expect(gateway.exactFlags, {true});
  });

  test('records the date the schedule runs to', () async {
    await scheduler.rebuild();

    expect(scheduler.scheduledUntil, DateTime(2027, 1, 22));
  });

  test('falls back to inexact alarms without the permission', () async {
    gateway.current = const NotificationAccess(
      notifications: true,
      exactAlarms: false,
      batteryExempt: true,
    );

    await scheduler.rebuild();

    expect(gateway.exactFlags, {false});
    expect(scheduler.access!.exactAlarms, isFalse);
  });

  test('a test adhan survives a rebuild until it is due', () async {
    final due = await scheduler.scheduleTest();
    expect(due, clock.add(const Duration(minutes: 2)));

    await scheduler.rebuild();

    expect(gateway.pending.keys, contains(testNotificationId));
  });

  test('a failure is reported and the next rebuild can recover', () async {
    gateway.failToSchedule = true;
    await scheduler.rebuild();
    expect(scheduler.failed, isTrue);
    expect(scheduler.scheduledUntil, isNull);

    gateway.failToSchedule = false;
    await scheduler.rebuild();
    expect(scheduler.failed, isFalse);
    expect(gateway.pending, isNotEmpty);
  });

  test('asks for notifications first, then the battery exemption', () async {
    gateway.current = const NotificationAccess(
      notifications: false,
      exactAlarms: true,
      batteryExempt: false,
    );

    await scheduler.requestPermissions();

    expect(gateway.requests, ['notifications', 'battery']);
  });

  test('one alarm that cannot be set does not stop the others', () async {
    gateway.failOn = (n) => n.title == 'Adhan: Asr' && n.at.day == 24;

    await scheduler.rebuild();

    expect(adhans(), hasLength(29 * 5 + 2));
    expect(scheduler.failed, isTrue);
    expect(scheduler.scheduledUntil, DateTime(2027, 1, 22));
  });

  test('a time that passes while scheduling is left out', () async {
    final asr = computeDayTimes(DateTime(2026, 12, 24), dhaka).asr;
    clock = asr.subtract(const Duration(seconds: 1));
    // Asr starts while the old alarms are being cancelled, and Android's
    // plugin refuses a time that has passed.
    gateway.onCancel = () => clock = asr.add(const Duration(seconds: 1));
    gateway.failOn = (n) => !n.at.isAfter(clock);

    await scheduler.rebuild();

    expect(scheduler.failed, isFalse);
    expect(adhans(), hasLength(29 * 5 + 2));
  });
}
