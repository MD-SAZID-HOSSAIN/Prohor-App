import 'package:flutter_test/flutter_test.dart';
import 'package:prayer_app/data/event_repository.dart';
import 'package:prayer_app/data/event_rules.dart';
import 'package:prayer_app/data/expense_repository.dart';
import 'package:prayer_app/data/models.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'expense_test.dart' show spend;
import 'test_db.dart';

DateTime dec(int day) => DateTime(2026, 12, day);

EventDetails trip(
  DateTime start, [
  DateTime? end,
  String name = 'Trip',
  int? budget,
  bool counts = true,
]) => (
  name: name,
  start: start,
  end: end ?? start,
  budgetPaisa: budget,
  countsInMonth: counts,
);

ExpenseEvent event(
  int id,
  DateTime start,
  DateTime end, {
  bool counts = true,
  int? budget,
}) => ExpenseEvent(
  id: id,
  name: 'e$id',
  start: start,
  end: end,
  budgetPaisa: budget,
  countsInMonth: counts,
  createdAt: DateTime(2026, 12, 1, 0, id),
);

void main() {
  final today = dec(25);

  test('an event is running, coming up or past', () {
    expect(eventStatus(event(1, dec(20), dec(25)), today), EventStatus.running);
    expect(eventStatus(event(1, dec(25), dec(30)), today), EventStatus.running);
    expect(
      eventStatus(event(1, dec(26), dec(30)), today),
      EventStatus.comingUp,
    );
    expect(eventStatus(event(1, dec(1), dec(24)), today), EventStatus.past);
  });

  test('the add window offers current and recently ended events', () {
    final events = [
      event(1, dec(24), dec(26)),
      event(2, dec(28), dec(29)),
      event(3, dec(10), dec(18)),
      event(4, dec(1), dec(17)),
    ];

    expect(
      [for (final e in offeredEvents(events, today, today)) e.id],
      [1, 2, 3],
    );
    // An expense dated inside an old event offers that event too.
    expect(
      [for (final e in offeredEvents(events, today, dec(5))) e.id],
      [1, 2, 3, 4],
    );
  });

  test('the event covering the date is chosen, the latest to start first', () {
    final events = [
      event(1, dec(20), dec(30)),
      event(2, dec(24), dec(26)),
      event(3, dec(28), dec(29)),
    ];

    expect(defaultEvent(events, today)?.id, 2);
    expect(defaultEvent(events, dec(21))?.id, 1);
    expect(defaultEvent(events, dec(19)), isNull);
  });

  group('stored', () {
    late Database db;
    late EventRepository events;
    late ExpenseRepository expenses;

    setUp(() async {
      db = await openTestDb();
      events = EventRepository(db, now: () => DateTime(2026, 12, 25, 10));
      expenses = ExpenseRepository(db);
    });
    tearDown(() => db.close());

    test('add, update and read back', () async {
      final id = await events.add(
        trip(dec(1), dec(3), 'Sylhet', 500000, false),
      );

      var saved = (await events.all()).single;
      expect((saved.name, saved.start, saved.end), ('Sylhet', dec(1), dec(3)));
      expect((saved.budgetPaisa, saved.countsInMonth), (500000, false));

      await events.update(id, trip(dec(2)));
      saved = (await events.all()).single;
      expect((saved.name, saved.budgetPaisa), ('Trip', null));
    });

    test('expenses on its dates can be added to an event', () async {
      await expenses.add(spend(10, on: dec(2)));
      await expenses.add(spend(20, on: dec(9)));
      final id = await events.add(trip(dec(1), dec(3)));

      final found = await events.looseExpensesBetween(dec(1), dec(3));
      await events.attach(found, id);

      final linked = [for (final e in await expenses.all()) e.eventId];
      expect(found, hasLength(1));
      expect(linked, [null, id]);
    });

    test('deleting an event keeps its expenses', () async {
      final id = await events.add(trip(dec(1)));
      await expenses.add(spend(10, on: dec(1), eventId: id));

      await events.delete(id);

      expect(await events.all(), isEmpty);
      expect((await expenses.all()).single.eventId, isNull);
    });

    test('an uncounted event is kept out of the month', () async {
      final id = await events.add(trip(dec(1), null, 'Wedding', null, false));
      await expenses.add(spend(500, on: dec(1), eventId: id));
      await expenses.add(spend(100, on: dec(2)));

      final month = splitByBudget(await expenses.all(), await events.all());

      expect([for (final e in month.counted) e.totalPaisa], [10000]);
      expect([for (final e in month.apart) e.totalPaisa], [50000]);
    });
  });

  test('the day of an event is counted from its start', () {
    expect(eventDay(event(1, dec(25), dec(28)), dec(26)), (day: 2, of: 4));
    expect(daysBetween(dec(26), DateTime(2027, 3, 1)), 65);
  });

  group('what a new cost leaves', () {
    Expense spent(int id, int taka, {int? eventId}) => Expense(
      id: id,
      item: '',
      category: ExpenseCategory.food,
      pricePaisa: taka * 100,
      quantityHundredths: 100,
      spentOn: dec(25),
      createdAt: dec(25),
      eventId: eventId,
    );

    ({String? event, int left})? after(
      List<ExpenseEvent> events, {
      int? monthBudget,
      int? eventId,
      int cost = 10000,
      int? replacing,
    }) => leftAfter(
      expenses: [spent(1, 240), spent(2, 500, eventId: 7)],
      events: events,
      monthBudget: monthBudget,
      date: dec(25),
      eventId: eventId,
      cost: cost,
      replacing: replacing,
    );

    test('of the event it goes into, when that has a budget', () {
      final events = [event(7, dec(25), dec(26), budget: 100000)];

      expect(after(events, monthBudget: 999900, eventId: 7), (
        event: 'e7',
        left: 40000,
      ));
      expect(after(events, eventId: 7, cost: 60000), (
        event: 'e7',
        left: -10000,
      ));
    });

    test('of the month otherwise, without counting an edit twice', () {
      final events = [event(7, dec(25), dec(26), counts: false)];

      expect(after(events, monthBudget: 100000), (event: null, left: 66000));
      expect(after(events, monthBudget: 100000, cost: 24000, replacing: 1), (
        event: null,
        left: 76000,
      ));
    });

    test('of nothing without a budget, or outside the month', () {
      final events = [event(7, dec(25), dec(26), counts: false)];

      expect(after(events), isNull);
      expect(after(events, monthBudget: 100000, eventId: 7), isNull);
    });
  });
}
