import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:prayer_app/data/cleanup.dart';
import 'package:prayer_app/data/due.dart';
import 'package:prayer_app/data/todo_repository.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;

import 'home_screen_test.dart' show dhakaTime;
import 'pump_app.dart';
import 'sheet_actions.dart';
import 'services/next_prayer_test.dart' show dhaka;

Future<void> addTask(WidgetTester tester, String title) async {
  await startTask(tester, title);
  await press(tester, 'Add task');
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
    await tester.enterText(
      find.byKey(const Key('task-title')),
      'Read Surah Yasin',
    );
    await press(tester, 'Save');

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

  testWidgets('delete is in the task, and asks first', (tester) async {
    await pumpTasks(tester);
    await addTask(tester, 'Call home');

    await tapAndSettle(tester, find.text('Call home'));
    await press(tester, 'Delete task');
    await tapAndSettle(tester, inDialog('Cancel'));
    expect(find.text('Call home'), findsOneWidget);

    await tapAndSettle(tester, find.text('Call home'));
    await press(tester, 'Delete task');
    await tapAndSettle(tester, inDialog('Delete'));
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

  testWidgets('a task can have a description, and need not', (tester) async {
    final app = await pumpTasks(tester);
    Future<void> typeNote(String text) =>
        tester.enterText(find.byKey(const Key('task-note')), text);

    await startTask(tester, 'Zakat');
    await typeNote('  Ask the imam about gold  ');
    await press(tester, 'Add task');
    await addTask(tester, 'plain');

    expect(find.text('Ask the imam about gold'), findsOneWidget);
    final rows = await app.db.query('todos', orderBy: 'id');
    expect(
      [for (final r in rows) r['note']],
      ['Ask the imam about gold', null],
    );

    // It is there when edited, and clearing it removes it.
    await tester.tap(find.text('Zakat'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('task-note')))
          .controller!
          .text,
      'Ask the imam about gold',
    );
    await typeNote('');
    await press(tester, 'Save');

    expect(find.text('Ask the imam about gold'), findsNothing);
    final first = (await app.db.query('todos', orderBy: 'id')).first;
    expect(first['note'], isNull);
  });

  testWidgets('a task typed in the bottom bar is for today', (tester) async {
    final app = await pumpTasks(tester);
    Future<void> type(String text) =>
        tester.enterText(find.byKey(const Key('quick-add')), text);

    await type('  Buy dates  ');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    await type('Water plants');
    await tapAndSettle(tester, find.byTooltip('Add'));
    await type('   ');
    await tapAndSettle(tester, find.byTooltip('Add'));

    final rows = await app.db.query('todos', orderBy: 'id');
    expect(
      [for (final r in rows) (r['title'], r['due_date'])],
      [('Buy dates', '2026-12-25'), ('Water plants', '2026-12-25')],
    );
    final field = tester.widget<TextField>(find.byKey(const Key('quick-add')));
    expect(field.controller!.text, '   ');
  });

  testWidgets('more options carries what was typed', (tester) async {
    await pumpTasks(tester);
    await tester.enterText(find.byKey(const Key('quick-add')), 'Visit');

    await tapAndSettle(tester, find.byTooltip('More options'));

    final title = tester.widget<TextField>(find.byKey(const Key('task-title')));
    expect(title.controller!.text, 'Visit');
  });

  testWidgets('the card shows how today is going', (tester) async {
    final db = await openWidgetTestDb();
    final repo = TodoRepository(db, now: () => dhakaTime(9));
    await repo.add('late', due: Due.today(DateTime(2026, 12, 20)));
    await repo.add('now', due: Due.today(DateTime(2026, 12, 25)));
    await repo.setCompleted(await repo.add('did it'), true);
    await pumpApp(tester, settings: dhaka, db: db, now: () => dhakaTime(10));
    await openTab(tester, 'Tasks');

    expect(find.text('2 left for today'), findsOneWidget);
    expect(find.text('1 done  ·  1 overdue'), findsOneWidget);
    expect(find.text('1/3'), findsOneWidget);

    await tapAndSettle(tester, checkboxOf('now'));
    await tapAndSettle(tester, checkboxOf('late'));
    expect(find.text('All done for today'), findsOneWidget);
    expect(find.text('3/3'), findsOneWidget);
  });

  testWidgets('the list can be narrowed', (tester) async {
    final db = await openWidgetTestDb();
    final repo = TodoRepository(db);
    final today = DateTime(2026, 12, 25);
    await repo.add('now', due: Due.today(today));
    await repo.add('soon', due: Due.tomorrow(today));
    await repo.add('whenever');
    await repo.setCompleted(await repo.add('did it'), true);
    await pumpApp(tester, settings: dhaka, db: db, now: () => dhakaTime(10));
    await openTab(tester, 'Tasks');

    void shows(List<String> titles) {
      for (final title in ['now', 'soon', 'whenever', 'did it']) {
        expect(
          find.text(title),
          titles.contains(title) ? findsOneWidget : findsNothing,
          reason: '$title in $titles',
        );
      }
    }

    shows(['now', 'soon', 'whenever', 'did it']);
    await tapAndSettle(tester, chip('Today 1'));
    shows(['now']);
    await tapAndSettle(tester, chip('Upcoming 1'));
    shows(['soon']);
    await tapAndSettle(tester, chip('Done 1'));
    shows(['did it']);
    await tapAndSettle(tester, chip('All'));
    shows(['now', 'soon', 'whenever', 'did it']);
  });

  testWidgets('a new task is not hidden by the filter', (tester) async {
    await pumpTasks(tester);
    await addTask(tester, 'first');

    await tapAndSettle(tester, chip('Upcoming 0'));
    await tester.enterText(find.byKey(const Key('quick-add')), 'Buy dates');
    await tapAndSettle(tester, find.byTooltip('Add'));
    expect(find.text('Buy dates'), findsOneWidget);

    await tapAndSettle(tester, chip('Done 0'));
    await addTask(tester, 'Water plants');
    expect(find.text('Water plants'), findsOneWidget);
  });

  testWidgets('a task cannot be left without a title', (tester) async {
    final app = await pumpTasks(tester);
    await addTask(tester, 'Read');

    await tapAndSettle(tester, find.text('Read'));
    await tester.enterText(find.byKey(const Key('task-title')), '  ');
    await tester.pumpAndSettle();
    await press(tester, 'Save');

    expect(find.text('Enter a title'), findsOneWidget);
    expect(find.text('Edit task'), findsOneWidget);
    expect((await app.db.query('todos')).single['title'], 'Read');
  });
}
