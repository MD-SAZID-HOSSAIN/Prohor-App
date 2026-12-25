import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:prayer_app/data/event_repository.dart';
import 'package:prayer_app/data/expense_repository.dart';
import 'package:prayer_app/data/models.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;

import 'data/events_test.dart' show dec, trip;
import 'data/expense_test.dart' show spend;
import 'expense_actions.dart';
import 'home_screen_test.dart' show dhakaTime;
import 'pump_app.dart';
import 'services/next_prayer_test.dart' show dhaka;

Finder entry(String title) => find.widgetWithText(ListTile, title);

void main() {
  setUpAll(tz_data.initializeTimeZones);

  Future<List<Map<String, Object?>>> rows(Database db) =>
      db.query('expenses', orderBy: 'id');

  Future<TestApp> openExpenses(WidgetTester tester, {Database? db}) async {
    final app = await pumpApp(
      tester,
      settings: dhaka,
      db: db,
      now: () => dhakaTime(10),
    );
    await openTab(tester, 'Expenses');
    return app;
  }

  Future<void> openEditor(WidgetTester tester) =>
      tapAndSettle(tester, addExpenseButton());

  Future<Database> dbWith(List<ExpenseDetails> expenses) async {
    final db = await openWidgetTestDb();
    var time = DateTime(2026, 12, 25, 8);
    final repo = ExpenseRepository(db, now: () => time);
    for (final expense in expenses) {
      await repo.add(expense);
      time = time.add(const Duration(minutes: 1));
    }
    return db;
  }

  testWidgets('an amount alone can be saved', (tester) async {
    final app = await openExpenses(tester);
    expect(find.textContaining('No expenses yet'), findsOneWidget);

    await openEditor(tester);
    expect(shownAmount(tester), '৳0');
    await enter(tester, '180');
    expect(shownAmount(tester), '৳180');
    expect(shows('save', 'Save ৳180'), findsOneWidget);
    await tapAndSettle(tester, save());

    final row = (await rows(app.db)).single;
    expect(row['price_paisa'], 18000);
    expect(row['quantity_hundredths'], 100);
    expect(row['category'], 'food');
    expect(row['spent_on'], '2026-12-25');
    expect(shows('month-card', '৳180'), findsOneWidget);
    expect(shows('day-2026-12-25', '৳180'), findsOneWidget);
  });

  testWidgets('no system keyboard is used for the amount', (tester) async {
    await openExpenses(tester);
    await openEditor(tester);

    expect(find.byType(TextField), findsNothing);
  });

  testWidgets('everything shows at once on your phone', (tester) async {
    final db = await dbWith([spend(60, item: 'Rickshaw')]);
    await EventRepository(db)
        .add(trip(dec(25), null, 'A long name for a trip', 100000));
    await openExpenses(tester, db: db);
    // A Redmi Note 10, with its status and navigation bars.
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.75;
    tester.view.padding = const FakeViewPadding(top: 80, bottom: 130);
    await tester.pumpAndSettle();
    await openEditor(tester);

    final keypadTop = tester.getRect(find.byKey(const Key('key-1'))).top;
    for (final part in [
      'amount',
      'left',
      'recent',
      'pick-food',
      'pick-other',
      'date',
      'note',
      'event',
    ]) {
      expect(
        tester.getRect(find.byKey(Key(part))).bottom,
        lessThanOrEqualTo(keypadTop),
        reason: part,
      );
    }
    expect(
      tester.getRect(save()).bottom,
      lessThanOrEqualTo((2400 - 130) / 2.75),
    );
  });

  testWidgets('the quantity multiplies the price', (tester) async {
    await openExpenses(tester);
    await openEditor(tester);

    await enter(tester, '12');
    await setNote(tester, 'Egg');
    await openExtra(tester, 'qty');
    for (var i = 0; i < 3; i++) {
      await tapAndSettle(tester, find.byTooltip('One more'));
    }
    await tapAndSettle(tester, button('Done'));
    expect(extra('qty', 'Qty 4'), findsOneWidget);
    expect(find.text('4 × ৳12 = ৳48'), findsOneWidget);
    await tapAndSettle(tester, save());

    expect(
      find.descendant(of: entry('Egg'), matching: find.text('Food · 4 × ৳12')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: entry('Egg'), matching: find.text('৳48')),
      findsOneWidget,
    );
  });

  testWidgets('half a kilo can be typed', (tester) async {
    final app = await openExpenses(tester);
    await openEditor(tester);

    await enter(tester, '80');
    await openExtra(tester, 'qty');
    await tester.enterText(find.byKey(const Key('quantity')), '0.5');
    await tapAndSettle(tester, button('Done'));
    expect(find.text('0.5 × ৳80 = ৳40'), findsOneWidget);
    await tapAndSettle(tester, save());

    expect((await rows(app.db)).single['quantity_hundredths'], 50);
  });

  testWidgets('a price and a quantity are needed', (tester) async {
    final app = await openExpenses(tester);
    await openEditor(tester);

    await openExtra(tester, 'qty');
    await tester.enterText(find.byKey(const Key('quantity')), '0');
    await tapAndSettle(tester, button('Done'));
    expect(find.text('Enter a quantity above 0'), findsOneWidget);
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();

    await tapAndSettle(tester, save());
    expect(find.text('Enter a price above 0'), findsOneWidget);
    expect(await rows(app.db), isEmpty);
  });

  testWidgets('save and add next keeps the screen open', (tester) async {
    final app = await openExpenses(tester);
    await openEditor(tester);
    await pick(tester, 'shopping');

    await enter(tester, '180');
    await setNote(tester, 'Rice');
    await tapAndSettle(tester, next());

    expect(shownAmount(tester), '৳0');
    expect(extra('note', 'Note'), findsOneWidget);
    await enter(tester, '60');
    await tapAndSettle(tester, next());

    expect(find.text('2 added, ৳240 so far'), findsOneWidget);
    expect(
      [for (final r in await rows(app.db)) r['category']],
      ['shopping', 'shopping'],
    );
  });

  testWidgets('a recent entry fills the screen', (tester) async {
    final db = await dbWith([
      spend(60, item: 'Rickshaw', category: ExpenseCategory.transport),
      spend(180, item: 'Lunch'),
    ]);
    await openExpenses(tester, db: db);
    await openEditor(tester);

    await tapAndSettle(tester, find.widgetWithText(ActionChip, 'Rickshaw ৳60'));

    expect(shownAmount(tester), '৳60');
    expect(extra('note', 'Rickshaw'), findsOneWidget);
    expect(picked(tester, 'transport'), isTrue);
    await tapAndSettle(tester, save());
    expect((await rows(db)).last['category'], 'transport');
  });

  testWidgets('the category used last is already chosen', (tester) async {
    final db = await dbWith([spend(50, category: ExpenseCategory.health)]);
    await openExpenses(tester, db: db);
    await openEditor(tester);

    expect(picked(tester, 'health'), isTrue);
    expect(picked(tester, 'food'), isFalse);
  });

  testWidgets('yesterday can be chosen', (tester) async {
    final app = await openExpenses(tester);
    await openEditor(tester);

    await enter(tester, '50');
    await openExtra(tester, 'date');
    await tapAndSettle(tester, chip('Yesterday'));
    expect(extra('date', 'Yesterday'), findsOneWidget);
    await tapAndSettle(tester, save());

    expect((await rows(app.db)).single['spent_on'], '2026-12-24');
    expect(find.byKey(const Key('day-2026-12-25')), findsNothing);
    expect(shows('day-2026-12-24', 'Yesterday'), findsOneWidget);
  });

  testWidgets('an entry can be edited and deleted', (tester) async {
    final db = await dbWith([spend(180, item: 'Lunch')]);
    await openExpenses(tester, db: db);

    await tapAndSettle(tester, entry('Lunch'));
    expect(shownAmount(tester), '৳180');
    // Holding the erase key clears the amount.
    await tester.longPress(find.byKey(const Key('key-<')));
    await tester.pump();
    await enter(tester, '200');
    await tapAndSettle(tester, save());
    expect(shows('month-card', '৳200'), findsOneWidget);

    await tapAndSettle(tester, entry('Lunch'));
    await tapAndSettle(tester, find.byTooltip('Delete expense'));
    await tapAndSettle(tester, find.text('Delete'));

    expect(await rows(db), isEmpty);
    expect(find.textContaining('No expenses yet'), findsOneWidget);
  });

  testWidgets('the add button covers no entry', (tester) async {
    final db = await dbWith([
      for (var i = 0; i < 30; i++) spend(10 + i, item: 'Item $i'),
    ]);
    await openExpenses(tester, db: db);
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.75;
    await tester.pumpAndSettle();

    final list = tester.getRect(find.byKey(const Key('expense-list')));
    expect(
      tester.getRect(addExpenseButton()).top,
      greaterThanOrEqualTo(list.bottom),
    );
    expect(find.byType(FloatingActionButton), findsNothing);
  });

  testWidgets('a category chip shows only that category', (tester) async {
    final db = await dbWith([
      spend(500, item: 'Old bill', on: DateTime(2026, 11, 10)),
      spend(180, item: 'Lunch'),
      spend(60, item: 'Bus', category: ExpenseCategory.transport),
    ]);
    await openExpenses(tester, db: db);
    expect(find.text('December 2026'), findsOneWidget);
    expect(find.text('Old bill'), findsNothing);
    expect(shows('chip-food', 'Food ৳180'), findsOneWidget);
    expect(shows('chip-transport', 'Transport ৳60'), findsOneWidget);

    await tapAndSettle(tester, find.byKey(const Key('chip-transport')));
    expect(entry('Bus'), findsOneWidget);
    expect(entry('Lunch'), findsNothing);
    expect(find.textContaining('Showing Transport only'), findsOneWidget);
    await tapAndSettle(tester, find.byKey(const Key('chip-transport')));
    expect(entry('Lunch'), findsOneWidget);

    await tapAndSettle(tester, find.byTooltip('Previous month'));
    expect(find.text('November 2026'), findsOneWidget);
    expect(shows('month-card', '৳500'), findsOneWidget);
    expect(entry('Old bill'), findsOneWidget);
    // The last seven days belong to now.
    expect(find.byKey(const Key('week')), findsNothing);
  });

  testWidgets('the breakdown lists every category with its share', (
    tester,
  ) async {
    final db = await dbWith([
      spend(180, item: 'Lunch'),
      spend(60, item: 'Bus', category: ExpenseCategory.transport),
    ]);
    await openExpenses(tester, db: db);

    await tapAndSettle(tester, find.byKey(const Key('breakdown')));

    expect(find.text('Where the money went'), findsOneWidget);
    expect(shows('category-food', '75%'), findsOneWidget);
    expect(shows('category-food', '৳180'), findsOneWidget);
    expect(shows('category-transport', '25%'), findsOneWidget);
    // Picking one there shows only that one.
    await tapAndSettle(tester, find.byKey(const Key('category-transport')));
    expect(find.text('Where the money went'), findsNothing);
    expect(entry('Lunch'), findsNothing);
    expect(entry('Bus'), findsOneWidget);
  });

  testWidgets('the last seven days can be seen and opened', (tester) async {
    final db = await dbWith([
      spend(240),
      spend(500, on: DateTime(2026, 12, 23)),
      spend(900, on: DateTime(2026, 12, 19)),
      spend(77, on: DateTime(2026, 12, 18)),
    ]);
    await openExpenses(tester, db: db);

    expect(shows('week', '৳234 a day'), findsOneWidget);
    expect(shows('week', '900'), findsOneWidget);
    expect(shows('week', 'Today'), findsOneWidget);
    expect(shows('week', '77'), findsNothing);
    await tapAndSettle(tester, find.byKey(const Key('bar-2026-12-23')));
    expect(find.text('Wed 23 Dec'), findsOneWidget);
  });

  testWidgets('a budget shows what is left, a day and over', (tester) async {
    final db = await dbWith([spend(240)]);
    await openExpenses(tester, db: db);

    await tapAndSettle(tester, find.text('Set a monthly budget'));
    await enter(tester, '1000');
    await tapAndSettle(tester, button('Save budget'));
    expect(shows('month-card', 'of ৳1,000'), findsOneWidget);
    expect(shows('month-card', '৳760 left'), findsOneWidget);
    // 25 to 31 December.
    expect(shows('month-card', '৳108 a day for 7 days'), findsOneWidget);

    // Typing replaces what was there.
    await tapAndSettle(tester, find.byKey(const Key('month-card')));
    await enter(tester, '200');
    await tapAndSettle(tester, button('Save budget'));
    expect(shows('month-card', '৳40 over'), findsOneWidget);
    expect(find.textContaining('a day for'), findsNothing);

    await tapAndSettle(tester, find.byKey(const Key('month-card')));
    await tapAndSettle(tester, find.text('৳10,000'));
    await tapAndSettle(tester, button('Save budget'));
    expect(shows('month-card', 'of ৳10,000'), findsOneWidget);

    await tapAndSettle(tester, find.byKey(const Key('month-card')));
    await tapAndSettle(tester, find.text('Remove budget'));
    expect(find.text('Set a monthly budget'), findsOneWidget);
  });

  testWidgets('a budget needs an amount', (tester) async {
    await openExpenses(tester);

    await tapAndSettle(tester, find.text('Set a monthly budget'));
    await tapAndSettle(tester, button('Save budget'));

    expect(find.text('Enter an amount above 0'), findsOneWidget);
  });

  testWidgets('it says what will be left after this', (tester) async {
    final db = await dbWith([spend(240, item: 'Lunch')]);
    await openExpenses(tester, db: db);
    await tapAndSettle(tester, find.text('Set a monthly budget'));
    await enter(tester, '1000');
    await tapAndSettle(tester, button('Save budget'));

    await openEditor(tester);
    expect(shows('left', '৳760 left this month'), findsOneWidget);
    await enter(tester, '100');
    expect(shows('left', '৳660 left this month after this'), findsOneWidget);
    await tapAndSettle(tester, find.byType(CloseButton));

    // Changing an expense does not count it twice.
    await tapAndSettle(tester, entry('Lunch'));
    expect(shows('left', '৳760 left this month after this'), findsOneWidget);
  });

  testWidgets('and what an event has left', (tester) async {
    final db = await openWidgetTestDb();
    await EventRepository(db).add(trip(dec(25), null, 'Trip', 100000));
    await openExpenses(tester, db: db);
    await openEditor(tester);

    expect(shows('left', 'Trip: ৳1,000 left'), findsOneWidget);
    await enter(tester, '1200');
    expect(shows('left', 'Trip: ৳200 over with this'), findsOneWidget);
  });

  testWidgets('Home shows the spending and can add to it', (tester) async {
    final db = await dbWith([spend(60, on: DateTime(2026, 12, 1)), spend(240)]);
    await pumpApp(tester, settings: dhaka, db: db, now: () => dhakaTime(10));

    expect(find.text('Spent today ৳240'), findsOneWidget);
    expect(find.text('This month ৳300'), findsOneWidget);

    await tapAndSettle(tester, find.widgetWithText(TextButton, 'Add expense'));
    await enter(tester, '10');
    await tapAndSettle(tester, save());
    expect(find.text('Spent today ৳250'), findsOneWidget);
  });

  testWidgets('the screens fit a small phone', (tester) async {
    final db = await dbWith([spend(123456, item: 'A very long item name')]);
    await openExpenses(tester, db: db);
    tester.view.physicalSize = const Size(640, 1280);
    await tester.pumpAndSettle();

    await openEditor(tester);

    expect(save(), findsOneWidget);
  });

  testWidgets("changing last month's budget leaves this month's", (
    tester,
  ) async {
    await pumpApp(
      tester,
      settings: dhaka,
      now: () => dhakaTime(10),
      budgets: {'2026-10': 2000000},
    );
    await openTab(tester, 'Expenses');
    expect(shows('month-card', 'of ৳20,000'), findsOneWidget);

    await tapAndSettle(tester, find.byTooltip('Previous month'));
    await tapAndSettle(tester, find.byKey(const Key('month-card')));
    expect(find.text('For November 2026 only'), findsOneWidget);
    await enter(tester, '5000');
    await tapAndSettle(tester, button('Save budget'));
    expect(shows('month-card', 'of ৳5,000'), findsOneWidget);

    await tapAndSettle(tester, find.byTooltip('Next month'));
    expect(shows('month-card', 'of ৳20,000'), findsOneWidget);
    await tapAndSettle(tester, find.byKey(const Key('month-card')));
    expect(find.text('From December 2026 onwards'), findsOneWidget);
  });

  testWidgets('typing a new price replaces the old one', (tester) async {
    final db = await dbWith([spend(180, item: 'Lunch')]);
    await openExpenses(tester, db: db);
    await tapAndSettle(tester, entry('Lunch'));

    await enter(tester, '200');

    expect(shownAmount(tester), '৳200');
  });

  testWidgets('and typing after a recent one replaces it', (tester) async {
    final db = await dbWith([spend(60, item: 'Rickshaw')]);
    await openExpenses(tester, db: db);
    await openEditor(tester);
    await tapAndSettle(tester, find.widgetWithText(ActionChip, 'Rickshaw ৳60'));

    await enter(tester, '75');

    expect(shownAmount(tester), '৳75');
  });

  testWidgets('tapping the quantity selects it, to type over', (tester) async {
    await openExpenses(tester);
    await openEditor(tester);
    await openExtra(tester, 'qty');

    await tapAndSettle(tester, find.byKey(const Key('quantity')));

    final field = tester.widget<TextField>(find.byKey(const Key('quantity')));
    expect(
      field.controller!.selection,
      const TextSelection(baseOffset: 0, extentOffset: 1),
    );
  });
}
