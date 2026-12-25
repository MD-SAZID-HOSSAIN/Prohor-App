import 'package:flutter_test/flutter_test.dart';
import 'package:prayer_app/data/expense_repository.dart';
import 'package:prayer_app/data/expense_summary.dart';
import 'package:prayer_app/data/models.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'test_db.dart';

ExpenseDetails spend(
  int taka, {
  String item = '',
  ExpenseCategory category = ExpenseCategory.food,
  int quantity = 1,
  DateTime? on,
  int? eventId,
}) => (
  item: item,
  category: category,
  pricePaisa: taka * 100,
  quantityHundredths: quantity * 100,
  spentOn: on ?? DateTime(2026, 12, 25),
  eventId: eventId,
);

void main() {
  late Database db;
  late ExpenseRepository repo;
  var clock = DateTime(2026, 12, 25, 10);

  setUp(() async {
    clock = DateTime(2026, 12, 25, 10);
    db = await openTestDb();
    repo = ExpenseRepository(db, now: () => clock);
  });
  tearDown(() => db.close());

  test('add, update and delete are saved', () async {
    final id = await repo.add(spend(12, item: 'Egg', quantity: 4));

    var saved = (await repo.all()).single;
    expect((saved.item, saved.totalPaisa), ('Egg', 4800));
    expect(saved.spentOn, DateTime(2026, 12, 25));

    await repo.update(id, spend(15, item: 'Egg'));
    saved = (await repo.all()).single;
    expect(saved.totalPaisa, 1500);

    await repo.delete(id);
    expect(await repo.all(), isEmpty);
  });

  test('a month is totalled by category and by day', () async {
    await repo.add(spend(100, on: DateTime(2026, 11, 30)));
    await repo.add(spend(50, on: DateTime(2026, 12, 1)));
    await repo.add(spend(180, on: DateTime(2026, 12, 25)));
    await repo.add(
      spend(
        60,
        category: ExpenseCategory.transport,
        on: DateTime(2026, 12, 25),
      ),
    );
    final all = await repo.all();

    final month = summarizeMonth(all, DateTime(2026, 12));

    expect(month.total, 29000);
    expect(month.byCategory, [
      (ExpenseCategory.food, 23000),
      (ExpenseCategory.transport, 6000),
    ]);
    expect(
      [for (final d in month.days) (d.day, d.total)],
      [(DateTime(2026, 12, 25), 24000), (DateTime(2026, 12, 1), 5000)],
    );
    expect(spentOn(all, DateTime(2026, 12, 25)), 24000);
  });

  test('recent entries are offered once each, newest first', () async {
    for (final (item, taka) in [('Rickshaw', 60), ('Lunch', 180)]) {
      clock = clock.add(const Duration(minutes: 1));
      await repo.add(spend(taka, item: item));
    }
    clock = clock.add(const Duration(minutes: 1));
    await repo.add(spend(60, item: 'rickshaw'));

    final recent = recentExpenses(await repo.all());

    expect([for (final e in recent) e.item], ['rickshaw', 'Lunch']);
  });

  test('a budget holds from its month until it is changed', () {
    final budgets = {'2026-10': 2000000, '2026-12': 2500000, '2027-02': 0};

    expect(budgetFor(budgets, DateTime(2026, 9)), isNull);
    expect(budgetFor(budgets, DateTime(2026, 11)), 2000000);
    expect(budgetFor(budgets, DateTime(2027, 1)), 2500000);
    expect(budgetFor(budgets, DateTime(2027, 3)), isNull);
  });

  test('a budget warns at 80% and says when it is over', () {
    expect(budgetLevel(7999, 10000), BudgetLevel.ok);
    expect(budgetLevel(8000, 10000), BudgetLevel.warning);
    expect(budgetLevel(10000, 10000), BudgetLevel.warning);
    expect(budgetLevel(10001, 10000), BudgetLevel.over);
  });

  test('shares add up to exactly a hundred', () {
    List<(ExpenseCategory, int)> of(List<int> amounts) => [
      for (final (i, a) in amounts.indexed) (ExpenseCategory.values[i], a),
    ];

    expect(shares(of([1, 1, 1])), [34, 33, 33]);
    expect(shares(of([8175, 2650, 2220, 1500, 500, 350, 140])), [
      53,
      17,
      14,
      10,
      3,
      2,
      1,
    ]);
    expect(shares(of([])), isEmpty);
  });

  test('what is left is spread over the rest of the month', () {
    final today = DateTime(2026, 12, 26);

    expect(dailyAllowance(446500, today), (paisa: 74400, days: 6));
    expect(dailyAllowance(5000, DateTime(2026, 12, 31)), (
      paisa: 5000,
      days: 1,
    ));
    expect(dailyAllowance(0, today), isNull);
    expect(dailyAllowance(-100, today), isNull);
  });

  test('the last seven days end today', () async {
    await repo.add(spend(10, on: DateTime(2026, 12, 19)));
    await repo.add(spend(20, on: DateTime(2026, 12, 18)));
    await repo.add(spend(30));
    await repo.add(spend(5));

    final week = lastSevenDays(await repo.all(), DateTime(2026, 12, 25));

    expect(
      [for (final (day, _) in week) day.day],
      [19, 20, 21, 22, 23, 24, 25],
    );
    expect([for (final (_, sum) in week) sum], [1000, 0, 0, 0, 0, 0, 3500]);
  });
}
