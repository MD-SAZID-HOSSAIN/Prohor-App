import 'package:sqflite/sqflite.dart';

import 'dates.dart';
import 'models.dart';

/// Events are never removed automatically. Its expenses are kept unless the
/// user asks for them to go with it.
class EventRepository {
  EventRepository(this._db, {this._now = DateTime.now});

  static const _table = 'events';
  final Database _db;
  final DateTime Function() _now;

  Future<int> add(EventDetails details) =>
      _db.insert(_table, {..._values(details), 'created_at': isoLocal(_now())});

  /// The latest to start first.
  Future<List<ExpenseEvent>> all() async {
    final rows = await _db.query(_table, orderBy: 'start_date DESC, id DESC');
    return rows.map(ExpenseEvent.fromRow).toList();
  }

  Future<void> update(int id, EventDetails details) =>
      _db.update(_table, _values(details), where: 'id = ?', whereArgs: [id]);

  Future<void> delete(int id, {bool withExpenses = false}) =>
      _db.transaction((txn) async {
        if (withExpenses) {
          await txn.delete('expenses', where: 'event_id = ?', whereArgs: [id]);
        } else {
          await txn.update(
            'expenses',
            {'event_id': null},
            where: 'event_id = ?',
            whereArgs: [id],
          );
        }
        await txn.delete(_table, where: 'id = ?', whereArgs: [id]);
      });

  /// IDs of expenses on these days that belong to no event.
  Future<List<int>> looseExpensesBetween(DateTime from, DateTime to) async {
    final rows = await _db.query(
      'expenses',
      columns: ['id'],
      where: 'event_id IS NULL AND spent_on BETWEEN ? AND ?',
      whereArgs: [dateKey(from), dateKey(to)],
    );
    return [for (final row in rows) row['id'] as int];
  }

  Future<void> attach(List<int> expenseIds, int eventId) =>
      _db.transaction((txn) async {
        for (final id in expenseIds) {
          await txn.update(
            'expenses',
            {'event_id': eventId},
            where: 'id = ?',
            whereArgs: [id],
          );
        }
      });

  Map<String, Object?> _values(EventDetails details) => {
    'name': details.name,
    'start_date': dateKey(details.start),
    'end_date': dateKey(details.end),
    'budget_paisa': details.budgetPaisa,
    'counts_in_month': details.countsInMonth ? 1 : 0,
  };
}
