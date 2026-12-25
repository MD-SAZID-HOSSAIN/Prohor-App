import 'package:sqflite/sqflite.dart';

import 'dates.dart';
import 'models.dart';

/// Expenses are never removed automatically.
class ExpenseRepository {
  ExpenseRepository(this._db, {this._now = DateTime.now});

  static const _table = 'expenses';
  final Database _db;
  final DateTime Function() _now;

  Future<int> add(ExpenseDetails details) =>
      _db.insert(_table, {..._values(details), 'created_at': isoLocal(_now())});

  /// Newest day first, and within a day the one added last.
  Future<List<Expense>> all() async {
    final rows = await _db.query(
      _table,
      orderBy: 'spent_on DESC, created_at DESC, id DESC',
    );
    return rows.map(Expense.fromRow).toList();
  }

  Future<void> update(int id, ExpenseDetails details) =>
      _db.update(_table, _values(details), where: 'id = ?', whereArgs: [id]);

  Future<void> delete(int id) =>
      _db.delete(_table, where: 'id = ?', whereArgs: [id]);

  Map<String, Object?> _values(ExpenseDetails details) => {
    'item': details.item,
    'category': details.category.name,
    'price_paisa': details.pricePaisa,
    'quantity_hundredths': details.quantityHundredths,
    'spent_on': dateKey(details.spentOn),
    'event_id': details.eventId,
  };
}
