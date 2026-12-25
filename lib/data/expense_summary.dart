import 'models.dart';

/// One day's entries and their total.
class DaySpending {
  DaySpending(this.day, this.entries);

  final DateTime day;
  final List<Expense> entries;

  int get total => sumOf(entries);
}

/// What was spent in a month or an event, ready to show.
class Spending {
  const Spending(this.total, this.byCategory, this.days);

  final int total;

  /// Largest first.
  final List<(ExpenseCategory, int)> byCategory;

  /// Newest first.
  final List<DaySpending> days;
}

int sumOf(Iterable<Expense> expenses) =>
    expenses.fold(0, (sum, expense) => sum + expense.totalPaisa);

int spentOn(List<Expense> expenses, DateTime day) =>
    sumOf(expenses.where((e) => e.spentOn == day));

/// [expenses] must be in the order the repository gives them.
Spending summarizeMonth(List<Expense> expenses, DateTime month) => summarize([
  for (final e in expenses)
    if (e.spentOn.year == month.year && e.spentOn.month == month.month) e,
]);

/// [expenses] must be in the order the repository gives them.
Spending summarize(List<Expense> expenses) {
  final categories = <ExpenseCategory, int>{};
  final days = <DateTime, List<Expense>>{};
  for (final e in expenses) {
    categories.update(
      e.category,
      (sum) => sum + e.totalPaisa,
      ifAbsent: () => e.totalPaisa,
    );
    days.putIfAbsent(e.spentOn, () => []).add(e);
  }
  final byCategory = [
    for (final entry in categories.entries) (entry.key, entry.value),
  ]..sort((a, b) => b.$2.compareTo(a.$2));
  return Spending(sumOf(expenses), byCategory, [
    for (final entry in days.entries) DaySpending(entry.key, entry.value),
  ]);
}

/// Up to [limit] different things bought before, the latest added first.
List<Expense> recentExpenses(List<Expense> expenses, {int limit = 5}) {
  final newestFirst = [...expenses]
    ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  final seen = <(String, int, ExpenseCategory)>{};
  return [
    for (final e in newestFirst)
      if (seen.add((e.item.toLowerCase(), e.pricePaisa, e.category))) e,
  ].take(limit).toList();
}

/// The budget for [month]: the latest one set in that month or before it.
/// [budgets] is keyed by 'YYYY-MM'; zero means it was removed.
int? budgetFor(Map<String, int> budgets, DateTime month) {
  final key = monthKey(month);
  final set = budgets.keys.where((k) => k.compareTo(key) <= 0).toList()..sort();
  if (set.isEmpty) return null;
  final amount = budgets[set.last]!;
  return amount > 0 ? amount : null;
}

/// 'YYYY-MM'.
String monthKey(DateTime month) =>
    '${month.year}-${'${month.month}'.padLeft(2, '0')}';

enum BudgetLevel { ok, warning, over }

/// A warning from 80% of the budget; over only when more is spent than it.
BudgetLevel budgetLevel(int spent, int budget) {
  if (spent > budget) return BudgetLevel.over;
  return spent * 100 >= budget * 80 ? BudgetLevel.warning : BudgetLevel.ok;
}

/// Whole percentages of the total, in the same order, adding up to exactly
/// 100: the spare points go to the largest remainders.
List<int> shares(List<(ExpenseCategory, int)> byCategory) {
  final total = byCategory.fold(0, (sum, c) => sum + c.$2);
  if (total == 0) return const [];
  final percent = [for (final (_, amount) in byCategory) amount * 100 ~/ total];
  int rest(int i) => byCategory[i].$2 * 100 % total;
  final order = List.generate(percent.length, (i) => i)
    ..sort((a, b) {
      final larger = rest(b).compareTo(rest(a));
      return larger != 0 ? larger : a.compareTo(b);
    });
  final spare = 100 - percent.fold<int>(0, (sum, p) => sum + p);
  for (final i in order.take(spare)) {
    percent[i]++;
  }
  return percent;
}

/// What can be spent a day, in whole taka, if [left] is to last from [today]
/// to the end of its month. Null once nothing is left.
({int paisa, int days})? dailyAllowance(int left, DateTime today) {
  if (left <= 0) return null;
  final days = DateTime(today.year, today.month + 1, 0).day - today.day + 1;
  return (paisa: left ~/ days ~/ 100 * 100, days: days);
}

/// The seven days up to [today], oldest first, with what was spent on each.
List<(DateTime, int)> lastSevenDays(List<Expense> expenses, DateTime today) => [
  for (var back = 6; back >= 0; back--)
    if (DateTime(today.year, today.month, today.day - back) case final day)
      (day, spentOn(expenses, day)),
];
