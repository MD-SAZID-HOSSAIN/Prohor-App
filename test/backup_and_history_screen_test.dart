import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:prayer_app/data/models.dart';
import 'package:prayer_app/data/prayer_log_repository.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;

import 'home_screen_test.dart' show dhakaTime;
import 'pump_app.dart';
import 'services/fake_files.dart';
import 'services/fake_gateway.dart';
import 'services/next_prayer_test.dart' show dhaka;

Future<void> tapAndSettle(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Finder button(String label) => find.widgetWithText(OutlinedButton, label);

void main() {
  setUpAll(tz_data.initializeTimeZones);

  const file = '''
{"app":"prayer_app","version":1,
 "prayer_log":[{"date":"2026-12-25","fajr":1}],
 "todos":[{"title":"restored task","completed":0,
           "created_at":"2026-12-20T10:00:00.000","completed_at":null}],
 "reminders":[{"title":"restored reminder",
               "remind_at":"2026-12-28T08:00:00.000","repeat":"daily"}]}
''';

  Future<FakeFiles> openSettings(
    WidgetTester tester, {
    DateTime Function()? now,
  }) async {
    final files = FakeFiles();
    await pumpApp(
      tester,
      settings: dhaka,
      files: files,
      now: now ?? () => dhakaTime(10),
    );
    await openTab(tester, 'Settings');
    return files;
  }

  testWidgets('export saves a dated file and remembers when', (tester) async {
    final files = await openSettings(tester);
    expect(find.text('Never exported'), findsOneWidget);

    await tapAndSettle(tester, button('Export'));

    expect(files.saved.keys, ['prayer-backup-2026-12-25.json']);
    expect(find.text('Last export: 25 Dec 2026'), findsOneWidget);
  });

  testWidgets('a cancelled export is not counted', (tester) async {
    final files = await openSettings(tester);
    files.cancelSave = true;

    await tapAndSettle(tester, button('Export'));

    expect(find.text('Never exported'), findsOneWidget);
  });

  testWidgets('an export over 30 days old is pointed out', (tester) async {
    var now = dhakaTime(10);
    await openSettings(tester, now: () => now);
    await tapAndSettle(tester, button('Export'));
    expect(find.textContaining('more than 30 days'), findsNothing);

    now = now.add(const Duration(days: 31));
    await openTab(tester, 'Home');
    await openTab(tester, 'Settings');

    expect(find.textContaining('more than 30 days'), findsOneWidget);
  });

  testWidgets('import shows the restored data everywhere', (tester) async {
    final files = FakeFiles()..toOpen = file;
    final gateway = FakeGateway();
    await pumpApp(
      tester,
      settings: dhaka,
      files: files,
      gateway: gateway,
      now: () => dhakaTime(10),
    );
    await openTab(tester, 'Settings');

    await tapAndSettle(tester, button('Import'));
    expect(find.textContaining('Imported 1 days'), findsOneWidget);
    expect(
      gateway.pending.values.map((n) => n.title),
      contains('restored reminder'),
    );

    await openTab(tester, 'Home');
    expect(find.text('restored task'), findsOneWidget);
    expect(find.text('restored reminder'), findsOneWidget);
    expect(
      tester
          .widget<CheckboxListTile>(
            find.widgetWithText(CheckboxListTile, 'Fajr'),
          )
          .value,
      isTrue,
    );
  });

  testWidgets('a wrong file is refused', (tester) async {
    final files = await openSettings(tester);
    files.toOpen = 'holiday photos';

    await tapAndSettle(tester, button('Import'));

    expect(find.textContaining('Nothing was changed'), findsOneWidget);
  });

  testWidgets('history counts prayers by month and day', (tester) async {
    final db = await openWidgetTestDb();
    final log = PrayerLogRepository(db);
    final day = DateTime(2026, 12, 24);
    await log.setStatus(day, PrayerSlot.fajr, PrayerStatus.prayed);
    await log.setStatus(day, PrayerSlot.dhuhr, PrayerStatus.missed);
    await log.setStatus(
      DateTime(2026, 12, 25),
      PrayerSlot.fajr,
      PrayerStatus.prayed,
    );

    await pumpApp(tester, settings: dhaka, db: db, now: () => dhakaTime(10));
    await openTab(tester, 'Prayers');
    await tapAndSettle(tester, find.byTooltip('History'));

    expect(find.text('December 2026'), findsOneWidget);
    expect(find.text('2 prayed, 1 missed'), findsOneWidget);
    await tapAndSettle(tester, find.text('December 2026'));
    expect(find.text('Thu 24 Dec'), findsOneWidget);
    expect(find.text('1 prayed, 1 missed'), findsOneWidget);
  });

  testWidgets('history says when nothing is marked', (tester) async {
    await pumpApp(tester, settings: dhaka, now: () => dhakaTime(10));
    await openTab(tester, 'Prayers');
    await tapAndSettle(tester, find.byTooltip('History'));

    expect(find.text('No prayers marked yet'), findsOneWidget);
  });
}
