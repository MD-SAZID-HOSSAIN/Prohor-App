import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:prayer_app/data/models.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;

import 'pump_app.dart';
import 'services/next_prayer_test.dart' show dhaka;

/// A clock reading in Dhaka (UTC+6) on 25 December 2026.
DateTime dhakaTime(int hour, [int minute = 0, int second = 0]) =>
    DateTime.utc(2026, 12, 25, hour - 6, minute, second);

Finder tick(String prayer) => find.widgetWithText(CheckboxListTile, prayer);

CheckboxListTile tickOf(WidgetTester tester, String prayer) =>
    tester.widget<CheckboxListTile>(tick(prayer));

void main() {
  setUpAll(tz_data.initializeTimeZones);

  final day = DateTime(2026, 12, 25);

  testWidgets('shows the next prayer and counts down to it', (tester) async {
    var now = dhakaTime(10);
    await pumpApp(tester, settings: dhaka, now: () => now);

    expect(find.text('Next: Dhuhr'), findsOneWidget);
    expect(find.text('in 2:01:00'), findsOneWidget);

    now = dhakaTime(10, 0, 1);
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('in 2:00:59'), findsOneWidget);
  });

  testWidgets('after Isha it shows the next day\'s Fajr', (tester) async {
    await pumpApp(tester, settings: dhaka, now: () => dhakaTime(20));

    expect(find.text('Next: Fajr'), findsOneWidget);
    expect(find.textContaining('Tomorrow, '), findsOneWidget);
  });

  testWidgets('only prayers that have started can be ticked', (tester) async {
    await pumpApp(tester, settings: dhaka, now: () => dhakaTime(13));

    expect(tickOf(tester, 'Fajr').onChanged, isNotNull);
    expect(tickOf(tester, 'Dhuhr').onChanged, isNotNull);
    expect(tickOf(tester, 'Asr').onChanged, isNull);
    expect(tickOf(tester, 'Maghrib').onChanged, isNull);
    expect(tickOf(tester, 'Isha').onChanged, isNull);
  });

  testWidgets('a prayer opens for ticking when its time comes', (tester) async {
    var now = dhakaTime(12);
    await pumpApp(tester, settings: dhaka, now: () => now);
    expect(tickOf(tester, 'Dhuhr').onChanged, isNull);

    now = dhakaTime(12, 1);
    await tester.pump(const Duration(seconds: 1));

    expect(tickOf(tester, 'Dhuhr').onChanged, isNotNull);
  });

  testWidgets('ticking saves "prayed" and unticking clears it', (tester) async {
    final app = await pumpApp(
      tester,
      settings: dhaka,
      now: () => dhakaTime(10),
    );

    await tester.tap(tick('Fajr'));
    await tester.pumpAndSettle();
    expect(tickOf(tester, 'Fajr').value, isTrue);
    expect(await app.log.getDay(day), {PrayerSlot.fajr: PrayerStatus.prayed});

    await tester.tap(tick('Fajr'));
    await tester.pumpAndSettle();
    expect(tickOf(tester, 'Fajr').value, isFalse);
    expect(await app.log.getDay(day), isEmpty);
  });

  testWidgets('marks are still there after a restart', (tester) async {
    final first = await pumpApp(
      tester,
      settings: dhaka,
      now: () => dhakaTime(10),
    );
    await tester.tap(tick('Fajr'));
    await tester.pumpAndSettle();

    await pumpApp(
      tester,
      settings: dhaka,
      db: first.db,
      now: () => dhakaTime(10, 30),
    );

    expect(tickOf(tester, 'Fajr').value, isTrue);
  });

  testWidgets('a missed prayer says so', (tester) async {
    final first = await pumpApp(
      tester,
      settings: dhaka,
      now: () => dhakaTime(10),
    );
    await first.log.setStatus(day, PrayerSlot.fajr, PrayerStatus.missed);

    await pumpApp(
      tester,
      settings: dhaka,
      db: first.db,
      now: () => dhakaTime(10),
    );

    expect(tickOf(tester, 'Fajr').value, isFalse);
    expect(
      find.descendant(
        of: tick('Fajr'),
        matching: find.textContaining('Missed'),
      ),
      findsOneWidget,
    );
  });
}
