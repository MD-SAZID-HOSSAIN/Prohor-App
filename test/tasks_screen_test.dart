import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:prayer_app/data/cleanup.dart';
import 'package:prayer_app/data/todo_repository.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;

import 'home_screen_test.dart' show dhakaTime;
import 'pump_app.dart';
import 'services/next_prayer_test.dart' show dhaka;

Finder dialogButton(String label) =>
    find.descendant(of: find.byType(AlertDialog), matching: find.text(label));

Finder checkboxOf(String title) => find.descendant(
  of: find.widgetWithText(ListTile, title),
  matching: find.byType(Checkbox),
);

Future<void> addTask(WidgetTester tester, String title) async {
  await tester.tap(find.byTooltip('Add task'));
  await tester.pumpAndSettle();
  await tester.enterText(find.byType(TextField), title);
  await tester.tap(dialogButton('Save'));
  await tester.pumpAndSettle();
}

Future<TestApp> pumpTasks(WidgetTester tester) async {
  final app = await pumpApp(tester, settings: dhaka, now: () => dhakaTime(10));
  await openTab(tester, 'Tasks');
  return app;
}

void main() {
  setUpAll(tz_data.initializeTimeZones);

  testWidgets('a task can be added', (tester) async {
    await pumpTasks(tester);
    expect(find.text('No tasks yet'), findsOneWidget);

    await addTask(tester, 'Read Quran');

    expect(find.text('Read Quran'), findsOneWidget);
    expect(find.text('No tasks yet'), findsNothing);
  });

  testWidgets('tapping a task edits its title', (tester) async {
    await pumpTasks(tester);
    await addTask(tester, 'Read');

    await tester.tap(find.text('Read'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Read Surah Yasin');
    await tester.tap(dialogButton('Save'));
    await tester.pumpAndSettle();

    expect(find.text('Read Surah Yasin'), findsOneWidget);
    expect(find.text('Read'), findsNothing);
  });

  testWidgets('complete and undo, with completed_at cleared', (tester) async {
    final app = await pumpTasks(tester);
    await addTask(tester, 'Zakat');

    await tester.tap(checkboxOf('Zakat'));
    await tester.pumpAndSettle();
    expect((await app.db.query('todos')).single['completed_at'], isNotNull);

    await tester.tap(checkboxOf('Zakat'));
    await tester.pumpAndSettle();
    final row = (await app.db.query('todos')).single;
    expect(row['completed'], 0);
    expect(row['completed_at'], isNull);
  });

  testWidgets('delete asks first', (tester) async {
    await pumpTasks(tester);
    await addTask(tester, 'Call home');

    await tester.tap(find.byTooltip('Delete Call home'));
    await tester.pumpAndSettle();
    await tester.tap(dialogButton('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Call home'), findsOneWidget);

    await tester.tap(find.byTooltip('Delete Call home'));
    await tester.pumpAndSettle();
    await tester.tap(dialogButton('Delete'));
    await tester.pumpAndSettle();
    expect(find.text('Call home'), findsNothing);
  });

  testWidgets('Home lists open tasks and ones finished today', (tester) async {
    final db = await openWidgetTestDb();
    var clock = DateTime(2026, 12, 24, 10);
    final repo = TodoRepository(db, now: () => clock);
    await repo.add('open');
    await repo.setCompleted(await repo.add('done yesterday'), true);
    clock = dhakaTime(9);
    await repo.setCompleted(await repo.add('done today'), true);

    await pumpApp(tester, settings: dhaka, db: db, now: () => dhakaTime(10));

    expect(find.widgetWithText(CheckboxListTile, 'open'), findsOneWidget);
    expect(find.widgetWithText(CheckboxListTile, 'done today'), findsOneWidget);
    expect(find.text('done yesterday'), findsNothing);
  });

  testWidgets('a task can be ticked from Home', (tester) async {
    final db = await openWidgetTestDb();
    await TodoRepository(db).add('open');
    final app = await pumpApp(
      tester,
      settings: dhaka,
      db: db,
      now: () => dhakaTime(10),
    );

    await tester.tap(find.widgetWithText(CheckboxListTile, 'open'));
    await tester.pumpAndSettle();

    expect((await app.db.query('todos')).single['completed'], 1);
  });

  testWidgets('old finished tasks disappear on resume', (tester) async {
    final db = await openWidgetTestDb();
    final repo = TodoRepository(db, now: () => DateTime(2026, 12, 20, 10));
    await repo.setCompleted(await repo.add('long done'), true);
    await pumpApp(
      tester,
      settings: dhaka,
      db: db,
      now: () => dhakaTime(10),
      onResume: () => runCleanup(db, now: dhakaTime(10)),
    );
    await openTab(tester, 'Tasks');
    expect(find.text('long done'), findsOneWidget);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();

    expect(find.text('long done'), findsNothing);
  });

  testWidgets('a finished task leaves Home at midnight', (tester) async {
    final db = await openWidgetTestDb();
    var now = dhakaTime(23, 59, 59);
    final repo = TodoRepository(db, now: () => now);
    await repo.setCompleted(await repo.add('done tonight'), true);
    await pumpApp(tester, settings: dhaka, db: db, now: () => now);
    expect(find.text('done tonight'), findsOneWidget);

    now = dhakaTime(24);
    await tester.pump(const Duration(seconds: 1));

    expect(find.text('done tonight'), findsNothing);
  });
}
