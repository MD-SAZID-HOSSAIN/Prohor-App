import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:prayer_app/data/due.dart';
import 'package:prayer_app/data/todo_repository.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;

import 'home_screen_test.dart' show dhakaTime;
import 'pump_app.dart';
import 'sheet_actions.dart';
import 'services/next_prayer_test.dart' show dhaka;

/// The titles and section headings of the Tasks screen, top to bottom.
List<String> listed(WidgetTester tester, List<String> wanted) {
  final found = [
    for (final text in wanted)
      for (final element in find.text(text).evaluate())
        if (element.findAncestorWidgetOfExactType<NavigationBar>() == null)
          (text, tester.getTopLeft(find.byWidget(element.widget)).dy),
  ]..sort((a, b) => a.$2.compareTo(b.$2));
  return [for (final (text, _) in found) text];
}

void main() {
  setUpAll(tz_data.initializeTimeZones);

  // Friday 25 December 2026 in the tests' clock.
  final today = DateTime(2026, 12, 25);

  Future<TestApp> openTasks(WidgetTester tester) async {
    final app = await pumpApp(
      tester,
      settings: dhaka,
      now: () => dhakaTime(10),
    );
    await openTab(tester, 'Tasks');
    return app;
  }

  Future<void> add(WidgetTester tester, String title, [String? choice]) async {
    await startTask(tester, title);
    if (choice != null) await tapAndSettle(tester, chip(choice));
    await press(tester, 'Add task');
  }

  Future<Map<String, Object?>> row(TestApp app) async =>
      (await app.db.query('todos')).single;

  testWidgets('a new task is due today', (tester) async {
    final app = await openTasks(tester);

    await add(tester, 'Read');

    expect(listed(tester, ['Today', 'Read']), ['Today', 'Read']);
    expect((await row(app))['due_date'], '2026-12-25');
    expect((await row(app))['period'], 'day');
  });

  testWidgets('each choice lands in its section', (tester) async {
    await openTasks(tester);

    await add(tester, 'whenever', 'No date');
    await add(tester, 'month', 'This month');
    await add(tester, 'tom', 'Tomorrow');
    await add(tester, 'now', 'Today');

    const wanted = [
      'Today',
      'now',
      'Tomorrow',
      'tom',
      'This month',
      'month',
      'No date',
      'whenever',
    ];
    expect(listed(tester, wanted), wanted);
  });

  testWidgets('a later month can be chosen', (tester) async {
    final app = await openTasks(tester);
    await startTask(tester, 'Passport');

    await tapAndSettle(tester, chip('Choose month'));
    await tapAndSettle(tester, find.text('March 2027'));
    expect(inSheet('Due March 2027'), findsOneWidget);
    await press(tester, 'Add task');

    expect(listed(tester, ['Later', 'Passport', 'March 2027']), [
      'Later',
      'Passport',
      'March 2027',
    ]);
    expect((await row(app))['due_date'], '2027-03-31');
    expect((await row(app))['period'], 'month');
  });

  testWidgets('a date can be picked', (tester) async {
    final app = await openTasks(tester);
    await startTask(tester, 'Visit');

    await tapAndSettle(tester, chip('Pick a date'));
    await tapAndSettle(tester, find.text('29'));
    await tapAndSettle(tester, find.text('OK'));
    await press(tester, 'Add task');

    expect((await row(app))['due_date'], '2026-12-29');
    expect(find.text('Tue 29 Dec'), findsOneWidget);
  });

  testWidgets('renaming an overdue task keeps its date', (tester) async {
    final db = await openWidgetTestDb();
    await TodoRepository(db)
        .add('old', due: Due(DuePeriod.week, DateTime(2026, 12, 18)));
    final app = await pumpApp(
      tester,
      settings: dhaka,
      db: db,
      now: () => dhakaTime(10),
    );
    await openTab(tester, 'Tasks');
    expect(listed(tester, ['Overdue', 'old']), ['Overdue', 'old']);

    await tapAndSettle(tester, find.text('old'));
    await tester.enterText(find.byKey(const Key('task-title')), 'renamed');
    await press(tester, 'Save');

    expect((await row(app))['due_date'], '2026-12-18');
    expect((await row(app))['period'], 'week');
  });

  testWidgets('an overdue task can be moved to today', (tester) async {
    final db = await openWidgetTestDb();
    await TodoRepository(db)
        .add('late', due: Due(DuePeriod.month, DateTime(2026, 11, 30)));
    final app = await pumpApp(
      tester,
      settings: dhaka,
      db: db,
      now: () => dhakaTime(10),
    );
    await openTab(tester, 'Tasks');

    await tapAndSettle(tester, find.text('Move to today'));

    expect((await row(app))['due_date'], '2026-12-25');
    expect((await row(app))['period'], 'day');
    expect(find.text('Overdue'), findsNothing);
  });

  testWidgets('an unfinished task becomes overdue at midnight', (tester) async {
    var now = dhakaTime(23, 59, 59);
    await pumpApp(tester, settings: dhaka, now: () => now);
    await openTab(tester, 'Tasks');
    await add(tester, 'tonight');
    expect(find.text('Overdue'), findsNothing);

    now = dhakaTime(24);
    await tester.pump(const Duration(seconds: 1));

    expect(listed(tester, ['Overdue', 'tonight']), ['Overdue', 'tonight']);
  });

  testWidgets('Home shows what is due and counts the rest', (tester) async {
    final db = await openWidgetTestDb();
    final repo = TodoRepository(db);
    await repo.add('late', due: Due.today(DateTime(2026, 12, 20)));
    await repo.add('now', due: Due.today(today));
    await repo.add('whenever');
    await repo.add('soon', due: Due.tomorrow(today));
    await repo.add('far', due: Due.month(DateTime(2027, 3)));

    await pumpApp(tester, settings: dhaka, db: db, now: () => dhakaTime(10));

    for (final title in ['late', 'now', 'whenever']) {
      expect(find.widgetWithText(CheckboxListTile, title), findsOneWidget);
    }
    expect(find.text('soon'), findsNothing);
    expect(find.text('far'), findsNothing);
    expect(find.text('2 more planned'), findsOneWidget);
    expect(find.text('Overdue'), findsOneWidget);
  });

  testWidgets('the screen and the form fit a small phone', (tester) async {
    final db = await openWidgetTestDb();
    await TodoRepository(db).add(
      'A task with a rather long title that has to wrap onto more lines',
      due: Due.today(DateTime(2026, 12, 1)),
    );
    await pumpApp(tester, settings: dhaka, db: db, now: () => dhakaTime(10));
    // 320 x 640, smaller than the phones this runs on. An overflow fails.
    tester.view.physicalSize = const Size(640, 1280);
    await tester.pumpAndSettle();

    await openTab(tester, 'Tasks');
    await tapAndSettle(tester, find.byTooltip('More options'));

    expect(chip('No date'), findsOneWidget);
  });
}
