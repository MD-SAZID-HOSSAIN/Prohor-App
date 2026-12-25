import 'package:sqflite/sqflite.dart';

import 'dates.dart';
import 'due.dart';
import 'models.dart';

class TodoRepository {
  TodoRepository(this._db, {this._now = DateTime.now});

  static const _table = 'todos';
  final Database _db;
  final DateTime Function() _now;

  Future<int> add(String title, {Due? due, String? note}) =>
      _db.insert(_table, {
        'title': title,
        'note': note,
        'created_at': isoLocal(_now()),
        ..._dueValues(due),
      });

  /// Open tasks first, then completed ones, oldest first in each group.
  Future<List<Todo>> all() async {
    final rows = await _db.query(_table, orderBy: 'completed, created_at, id');
    return rows.map(Todo.fromRow).toList();
  }

  Future<void> rename(int id, String title) => _update(id, {'title': title});

  /// A null [note] removes the description.
  Future<void> setNote(int id, String? note) => _update(id, {'note': note});

  /// A null [due] leaves the task without a date.
  Future<void> setDue(int id, Due? due) => _update(id, _dueValues(due));

  /// Un-completing clears completed_at, so cleanup cannot remove the task.
  Future<void> setCompleted(int id, bool completed) => _update(id, {
    'completed': completed ? 1 : 0,
    'completed_at': completed ? isoLocal(_now()) : null,
  });

  Future<void> delete(int id) =>
      _db.delete(_table, where: 'id = ?', whereArgs: [id]);

  Map<String, Object?> _dueValues(Due? due) => {
    'period': due?.period.name,
    'due_date': due == null ? null : dateKey(due.date),
  };

  Future<void> _update(int id, Map<String, Object?> values) =>
      _db.update(_table, values, where: 'id = ?', whereArgs: [id]);
}
