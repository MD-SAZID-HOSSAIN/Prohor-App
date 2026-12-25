import 'package:flutter/foundation.dart';

import 'data/event_repository.dart';
import 'data/expense_repository.dart';
import 'data/expense_summary.dart';
import 'data/models.dart';
import 'data/settings.dart';

/// The expenses, events and budget, shared by the screens.
class ExpenseList extends ChangeNotifier {
  ExpenseList(this._repo, this._events, this._store);

  final ExpenseRepository _repo;
  final EventRepository _events;
  final SettingsStore _store;
  List<Expense>? _expenses;
  List<ExpenseEvent> _allEvents = const [];

  /// Newest first. Null until loaded.
  List<Expense>? get expenses => _expenses;

  /// The latest to start first.
  List<ExpenseEvent> get events => _allEvents;

  /// Null once it has been deleted.
  ExpenseEvent? event(int id) =>
      _allEvents.where((e) => e.id == id).firstOrNull;

  int? budget(DateTime month) => budgetFor(_store.budgets, month);

  /// Sets the budget from [month] on, or with [onlyThisMonth] for [month]
  /// alone. Null removes it.
  Future<void> setBudget(
    DateTime month,
    int? paisa, {
    bool onlyThisMonth = false,
  }) async {
    final budgets = {..._store.budgets};
    final next = DateTime(month.year, month.month + 1);
    if (onlyThisMonth && !budgets.containsKey(monthKey(next))) {
      // The months after it keep what they had.
      budgets[monthKey(next)] = budgetFor(budgets, next) ?? 0;
    }
    budgets[monthKey(month)] = paisa ?? 0;
    await _store.saveBudgets(budgets);
    notifyListeners();
  }

  Future<void> load() async {
    final events = await _events.all();
    _expenses = await _repo.all();
    _allEvents = events;
    notifyListeners();
  }

  Future<void> add(ExpenseDetails details) async {
    await _repo.add(details);
    await load();
  }

  Future<void> update(int id, ExpenseDetails details) async {
    await _repo.update(id, details);
    await load();
  }

  Future<void> delete(int id) async {
    await _repo.delete(id);
    await load();
  }

  Future<int> addEvent(EventDetails details) async {
    final id = await _events.add(details);
    await load();
    return id;
  }

  Future<void> updateEvent(int id, EventDetails details) async {
    await _events.update(id, details);
    await load();
  }

  Future<void> deleteEvent(int id, {bool withExpenses = false}) async {
    await _events.delete(id, withExpenses: withExpenses);
    await load();
  }

  /// Expenses on these days that are in no event yet.
  Future<List<int>> looseExpenses(DateTime from, DateTime to) =>
      _events.looseExpensesBetween(from, to);

  Future<void> addToEvent(List<int> expenseIds, int eventId) async {
    await _events.attach(expenseIds, eventId);
    await load();
  }
}
