import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:prayer_app/data/models.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;

import 'home_screen_test.dart' show dhakaTime;
import 'pump_app.dart';
import 'services/next_prayer_test.dart' show dhaka;

Finder mark(String prayer, String status) => find.byTooltip('$prayer: $status');

IconButton button(WidgetTester tester, Finder finder) =>
    tester.widget<IconButton>(
      find.ancestor(of: finder, matching: find.byType(IconButton)),
    );

void main() {
  setUpAll(tz_data.initializeTimeZones);

  final today = DateTime(2026, 12, 25);
  final yesterday = DateTime(2026, 12, 24);

  testWidgets('a tap cycles not marked, prayed, missed', (tester) async {
    final app = await pumpApp(
      tester,
      settings: dhaka,
      now: () => dhakaTime(10),
    );
    await openTab(tester, 'Prayers');

    Future<void> tapFrom(String status) async {
      await tester.tap(mark('Fajr', status));
      await tester.pumpAndSettle();
    }

    await tapFrom('not marked');
    expect(await app.log.getDay(today), {PrayerSlot.fajr: PrayerStatus.prayed});
    await tapFrom('prayed');
    expect(await app.log.getDay(today), {PrayerSlot.fajr: PrayerStatus.missed});
    await tapFrom('missed');
    expect(await app.log.getDay(today), isEmpty);
    expect(mark('Fajr', 'not marked'), findsOneWidget);
  });

  testWidgets('a prayer that has not started cannot be marked', (tester) async {
    await pumpApp(tester, settings: dhaka, now: () => dhakaTime(10));
    await openTab(tester, 'Prayers');

    expect(button(tester, mark('Isha', 'not marked')).onPressed, isNull);
    expect(button(tester, mark('Fajr', 'not marked')).onPressed, isNotNull);
  });

  testWidgets('an earlier day can be corrected', (tester) async {
    final app = await pumpApp(
      tester,
      settings: dhaka,
      now: () => dhakaTime(10),
    );
    await openTab(tester, 'Prayers');
    expect(find.textContaining('Today, '), findsOneWidget);

    await tester.tap(find.byTooltip('Previous day'));
    await tester.pumpAndSettle();
    expect(find.text('Thursday, 24 December'), findsOneWidget);

    await tester.tap(mark('Isha', 'not marked'));
    await tester.pumpAndSettle();

    expect(await app.log.getDay(yesterday), {
      PrayerSlot.isha: PrayerStatus.prayed,
    });
    expect(await app.log.getDay(today), isEmpty);
  });

  testWidgets('the day view does not go past today', (tester) async {
    await pumpApp(tester, settings: dhaka, now: () => dhakaTime(10));
    await openTab(tester, 'Prayers');

    expect(button(tester, find.byTooltip('Next day')).onPressed, isNull);
  });

  testWidgets('the week view shows seven days of times', (tester) async {
    await pumpApp(tester, settings: dhaka, now: () => dhakaTime(10));
    await openTab(tester, 'Prayers');

    await tester.tap(find.text('Week'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Dhuhr +2, Maghrib +3 min'), findsOneWidget);
    expect(find.textContaining('Today, '), findsOneWidget);
    expect(find.text('Thursday, 31 December'), findsOneWidget);
  });
}
