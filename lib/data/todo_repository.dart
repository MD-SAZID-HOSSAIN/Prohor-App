import 'package:sqflite/sqflite.dart';

import 'dates.dart';
import 'models.dart';

class TodoRepository {
  TodoRepository(this._db, {this._now = DateTime.now});

  static const _table = 'todos';
  final Database _db;
  final DateTime Function() _now;

  Future<int> add(String title) =>
      _db.insert(_table, {'title': title, 'created_at': isoLocal(_now())});

  /// Open tasks first, then completed ones, oldest first in each group.
  Future<List<Todo>> all() async {
    final rows = await _db.query(_table, orderBy: 'completed, created_at, id');
    return rows.map(Todo.fromRow).toList();
  }

  Future<void> rename(int id, String title) => _update(id, {'title': title});

  /// Un-completing clears completed_at, so cleanup cannot remove the task.
  Future<void> setCompleted(int id, bool completed) => _update(id, {
    'completed': completed ? 1 : 0,
    'completed_at': completed ? isoLocal(_now()) : null,
  });

  Future<void> delete(int id) =>
      _db.delete(_table, where: 'id = ?', whereArgs: [id]);

  Future<void> _update(int id, Map<String, Object?> values) =>
      _db.update(_table, values, where: 'id = ?', whereArgs: [id]);
}
