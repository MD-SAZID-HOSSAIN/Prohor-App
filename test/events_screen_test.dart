import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:prayer_app/data/event_repository.dart';
import 'package:prayer_app/data/expense_repository.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;

import 'data/events_test.dart' show dec, trip;
import 'data/expense_test.dart' show spend;
import 'expense_actions.dart';
import 'home_screen_test.dart' show dhakaTime;
import 'pump_app.dart';
import 'services/next_prayer_test.dart' show dhaka;

Future<void> type(WidgetTester tester, String key, String text) =>
    tester.enterText(find.byKey(Key(key)), text);

void main() {
  setUpAll(tz_data.initializeTimeZones);

  Future<TestApp> open(WidgetTester tester, {Database? db}) async {
    final app = await pumpApp(
      tester,
      settings: dhaka,
      db: db,
      now: () => dhakaTime(10),
    );
    await openTab(tester, 'Expenses');
    return app;
  }

  Future<void> showEvents(WidgetTester tester) =>
      tapAndSettle(tester, find.text('Events'));

  Future<void> addExpense(WidgetTester tester, String price) async {
    await tapAndSettle(tester, addExpenseButton());
    await enter(tester, price);
    await tapAndSettle(tester, save());
  }

  testWidgets('a one day event with a budget', (tester) async {
    final app = await open(tester);
    await showEvents(tester);
    expect(find.textContaining('No events yet'), findsOneWidget);

    await tapAndSettle(tester, find.byKey(const Key('new-event')));
    await type(tester, 'name', 'Eid shopping');
    await type(tester, 'event-budget', '1000');
    await tapAndSettle(tester, button('Save'));

    final row = (await app.db.query('events')).single;
    expect((row['start_date'], row['end_date']), ('2026-12-25', '2026-12-25'));
    // Not added to the month unless it is turned on.
    expect((row['budget_paisa'], row['counts_in_month']), (100000, 0));
    expect(find.text('Happening now'), findsOneWidget);
    final card = 'event-${row['id']}';
    expect(shows(card, '৳0'), findsOneWidget);
    expect(shows(card, 'of ৳1,000'), findsOneWidget);
    expect(shows(card, '৳1,000 left'), findsOneWidget);
    expect(shows(card, 'Not in the month'), findsOneWidget);
  });

  testWidgets('several days, picked from and to', (tester) async {
    final app = await open(tester);
    await showEvents(tester);
    await tapAndSettle(tester, find.byKey(const Key('new-event')));
    await type(tester, 'name', 'Trip');

    await tapAndSettle(tester, find.text('Several days'));
    await tapAndSettle(tester, find.byKey(const Key('to')));
    await tapAndSettle(tester, find.text('28'));
    await tapAndSettle(tester, find.text('OK'));
    await tapAndSettle(tester, button('Save'));

    final row = (await app.db.query('events')).single;
    expect((row['start_date'], row['end_date']), ('2026-12-25', '2026-12-28'));
  });

  testWidgets('an event needs a name and a sound budget', (tester) async {
    final app = await open(tester);
    await showEvents(tester);
    await tapAndSettle(tester, find.byKey(const Key('new-event')));
    await type(tester, 'event-budget', 'lots');

    await tapAndSettle(tester, button('Save'));

    expect(find.text('Enter a name'), findsOneWidget);
    expect(
      find.text('Enter an amount above 0, or leave empty'),
      findsOneWidget,
    );
    expect(await app.db.query('events'), isEmpty);
  });

  testWidgets('expenses go into the running event', (tester) async {
    final db = await openWidgetTestDb();
    final id = await EventRepository(db).add(trip(dec(24), dec(26)));
    await open(tester, db: db);

    await addExpense(tester, '60');

    expect((await db.query('expenses')).single['event_id'], id);
  });

  testWidgets('None, or a date outside, leaves it out', (tester) async {
    final db = await openWidgetTestDb();
    await EventRepository(db).add(trip(dec(25)));
    await open(tester, db: db);
    await tapAndSettle(tester, addExpenseButton());
    expect(extra('event', 'Trip'), findsOneWidget);

    Future<void> date(String day) async {
      await openExtra(tester, 'date');
      await tapAndSettle(tester, chip(day));
    }

    await date('Yesterday');
    expect(extra('event', 'No event'), findsOneWidget);
    await date('Today');
    await openExtra(tester, 'event');
    await tapAndSettle(tester, chip('None'));
    await enter(tester, '60');
    await tapAndSettle(tester, save());

    expect((await db.query('expenses')).single['event_id'], isNull);
  });

  testWidgets('a new event offers the expenses on its date', (tester) async {
    final db = await openWidgetTestDb();
    await ExpenseRepository(db).add(spend(60, on: dec(25)));
    await open(tester, db: db);
    await showEvents(tester);
    await tapAndSettle(tester, find.byKey(const Key('new-event')));
    await type(tester, 'name', 'Outing');

    await tapAndSettle(tester, button('Save'));
    expect(find.textContaining('1 expense'), findsOneWidget);
    await tapAndSettle(tester, find.text('Yes, add them'));

    expect((await db.query('expenses')).single['event_id'], isNotNull);
    expect(find.text('৳60'), findsOneWidget);
  });

  testWidgets('saying no leaves them alone', (tester) async {
    final db = await openWidgetTestDb();
    await ExpenseRepository(db).add(spend(60, on: dec(25)));
    await open(tester, db: db);
    await showEvents(tester);
    await tapAndSettle(tester, find.byKey(const Key('new-event')));
    await type(tester, 'name', 'Outing');

    await tapAndSettle(tester, button('Save'));
    await tapAndSettle(tester, find.text('No'));

    expect((await db.query('expenses')).single['event_id'], isNull);
  });

  testWidgets('events are grouped and say what is over', (tester) async {
    final db = await openWidgetTestDb();
    final events = EventRepository(db);
    final over = await events.add(trip(dec(25), null, 'Now', 5000));
    final soon = await events.add(trip(dec(30), null, 'Soon', 1000000));
    final before = await events.add(trip(dec(1), null, 'Before'));
    await ExpenseRepository(db).add(spend(60, on: dec(25), eventId: over));
    await open(tester, db: db);
    await showEvents(tester);

    for (final heading in ['Happening now', 'Coming up', 'Past']) {
      expect(find.text(heading), findsOneWidget);
    }
    expect(shows('event-$over', '৳60'), findsOneWidget);
    expect(shows('event-$over', 'of ৳50'), findsOneWidget);
    expect(shows('event-$over', '৳10 over'), findsOneWidget);
    expect(shows('event-$soon', '30 Dec  ·  in 5 days'), findsOneWidget);
    expect(shows('event-$soon', 'Budget ৳10,000'), findsOneWidget);
    expect(shows('event-$before', '1'), findsOneWidget);
    expect(shows('event-$before', 'DEC'), findsOneWidget);
  });

  testWidgets('a running event says the day and what is left a day', (
    tester,
  ) async {
    final db = await openWidgetTestDb();
    final id = await EventRepository(db)
        .add(trip(dec(24), dec(27), 'Tour', 1500000));
    await ExpenseRepository(db).add(spend(6400, on: dec(24), eventId: id));
    await open(tester, db: db);
    await showEvents(tester);

    expect(
      shows('event-$id', '24 Dec to 27 Dec  ·  Day 2 of 4'),
      findsOneWidget,
    );
    expect(
      shows('event-$id', '৳8,600 left  ·  about ৳2,866 a day'),
      findsOneWidget,
    );
  });

  testWidgets('an event can be opened, added to and deleted', (tester) async {
    final db = await openWidgetTestDb();
    final id = await EventRepository(db).add(trip(dec(25), null, 'Fair'));
    await open(tester, db: db);
    await showEvents(tester);

    await tapAndSettle(tester, find.text('Fair'));
    await addExpense(tester, '75');
    expect(find.text('৳75 spent'), findsOneWidget);
    expect((await db.query('expenses')).single['event_id'], id);

    // Deleting is inside the form.
    await tapAndSettle(tester, find.byTooltip('Edit event'));
    await tapAndSettle(tester, find.text('Delete event'));
    expect(find.textContaining('Its expenses are kept'), findsOneWidget);
    await tapAndSettle(tester, find.text('Delete'));

    expect(await db.query('events'), isEmpty);
    expect((await db.query('expenses')).single['event_id'], isNull);
    expect(find.textContaining('No events yet'), findsOneWidget);
  });

  testWidgets('an uncounted event stays out of the month', (tester) async {
    final db = await openWidgetTestDb();
    final id = await EventRepository(db)
        .add(trip(dec(25), null, 'Wedding', null, false));
    final expenses = ExpenseRepository(db);
    await expenses.add(spend(40000, on: dec(25), eventId: id));
    await expenses.add(spend(100, on: dec(25)));

    await open(tester, db: db);

    expect(shows('month-card', '৳100'), findsOneWidget);
    expect(shows('month-card', 'Plus ৳40,000 in events'), findsOneWidget);
    expect(shows('day-2026-12-25', '৳100'), findsOneWidget);
  });

  testWidgets('any day can be looked at and added to', (tester) async {
    final db = await openWidgetTestDb();
    await ExpenseRepository(db).add(spend(90, item: 'Tea', on: dec(20)));
    await open(tester, db: db);

    await tapAndSettle(tester, find.byTooltip('Look at a day'));
    await tapAndSettle(tester, find.text('20'));
    await tapAndSettle(tester, find.text('OK'));

    expect(find.text('Sun 20 Dec'), findsOneWidget);
    expect(find.text('Spent ৳90'), findsOneWidget);
    await addExpense(tester, '10');
    expect(find.text('Spent ৳100'), findsOneWidget);
    expect(find.byType(FloatingActionButton), findsNothing);
    expect((await db.query('expenses')).last['spent_on'], '2026-12-20');
  });

  testWidgets('Home says what a running event has left', (tester) async {
    final db = await openWidgetTestDb();
    final id = await EventRepository(db)
        .add(trip(dec(25), null, 'Tour', 1500000));
    await ExpenseRepository(db).add(spend(6400, on: dec(25), eventId: id));
    await pumpApp(tester, settings: dhaka, db: db, now: () => dhakaTime(10));

    await tapAndSettle(tester, find.text('Tour: ৳8,600 left'));

    expect(find.text('৳6,400 spent'), findsOneWidget);
    expect(find.text('৳8,600 left of ৳15,000'), findsOneWidget);
  });

  testWidgets('event costs stay out of the month until turned on', (
    tester,
  ) async {
    final db = await openWidgetTestDb();
    final id = await EventRepository(db)
        .add(trip(dec(25), null, 'Trip', null, false));
    final expenses = ExpenseRepository(db);
    await expenses.add(spend(500, item: 'Hotel', on: dec(25), eventId: id));
    await expenses.add(spend(100, item: 'Bus', on: dec(25)));
    await open(tester, db: db);

    // Only what belongs to the month is listed and counted.
    expect(shows('month-card', '৳100'), findsOneWidget);
    expect(shows('day-2026-12-25', '৳100'), findsOneWidget);
    expect(find.text('Hotel'), findsNothing);
    expect(find.text('Bus'), findsOneWidget);

    await tapAndSettle(tester, find.text('Plus ৳500 in events'));
    await tapAndSettle(tester, find.text('Trip'));
    await tapAndSettle(tester, find.text('Add to the month'));
    expect((await db.query('events')).single['counts_in_month'], 1);

    await tapAndSettle(tester, find.byType(BackButton));
    await tapAndSettle(tester, find.text('Month'));
    expect(shows('month-card', '৳600'), findsOneWidget);
    expect(find.text('Hotel'), findsOneWidget);
    expect(find.textContaining('in events'), findsNothing);
  });

  testWidgets('it says when an expense is not added to the month', (
    tester,
  ) async {
    final db = await openWidgetTestDb();
    await EventRepository(db).add(trip(dec(25), null, 'Trip', null, false));
    await open(tester, db: db);

    await addExpense(tester, '60');

    expect(find.text('Saved in Trip. Not added to the month.'), findsOneWidget);
  });

  Future<Database> withWedding() async {
    final db = await openWidgetTestDb();
    final id = await EventRepository(db)
        .add(trip(dec(25), null, 'Wedding', null, false));
    final expenses = ExpenseRepository(db);
    await expenses.add(spend(500, on: dec(25), eventId: id));
    await expenses.add(spend(100, on: dec(25)));
    return db;
  }

  Future<void> askToDelete(WidgetTester tester, Database db) async {
    await open(tester, db: db);
    await showEvents(tester);
    await tapAndSettle(tester, find.text('Wedding'));
    await tapAndSettle(tester, find.byTooltip('Edit event'));
    await tapAndSettle(tester, find.text('Delete event'));
    expect(
      find.textContaining('৳500 of expenses that are not in the month'),
      findsOneWidget,
    );
  }

  testWidgets('deleting it does not add to the month unasked', (tester) async {
    final db = await withWedding();
    await askToDelete(tester, db);

    await tapAndSettle(tester, find.text('Cancel'));

    expect(await db.query('events'), hasLength(1));
    expect((await db.query('expenses')).first['event_id'], isNotNull);
  });

  testWidgets('its costs can be added to the month', (tester) async {
    final db = await withWedding();
    await askToDelete(tester, db);

    await tapAndSettle(tester, find.text('Add to month'));

    expect(await db.query('events'), isEmpty);
    expect(await db.query('expenses'), hasLength(2));
    await tapAndSettle(tester, find.text('Month'));
    expect(shows('month-card', '৳600'), findsOneWidget);
  });

  testWidgets('or deleted with it', (tester) async {
    final db = await withWedding();
    await askToDelete(tester, db);

    await tapAndSettle(tester, find.text('Delete expenses too'));

    expect(await db.query('events'), isEmpty);
    expect((await db.query('expenses')).single['price_paisa'], 10000);
  });

  testWidgets("Home's today matches the month", (tester) async {
    final db = await withWedding();
    await pumpApp(tester, settings: dhaka, db: db, now: () => dhakaTime(10));

    expect(find.text('Spent today ৳100, plus ৳500 in events'), findsOneWidget);
  });

  testWidgets('a day page keeps event costs apart', (tester) async {
    final db = await withWedding();
    await open(tester, db: db);

    await tapAndSettle(tester, find.byTooltip('Look at a day'));
    await tapAndSettle(tester, find.text('OK'));

    // The same figure as the chart and Home give for the day.
    expect(find.text('Spent ৳100'), findsOneWidget);
    expect(shows('day-apart', 'Not in the month'), findsOneWidget);
    expect(shows('day-apart', '৳500'), findsOneWidget);
    expect(find.byType(ListTile), findsNWidgets(2));
  });
}
