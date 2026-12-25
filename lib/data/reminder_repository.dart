import 'package:sqflite/sqflite.dart';

import 'dates.dart';
import 'models.dart';

class ReminderRepository {
  ReminderRepository(this._db, {this._now = DateTime.now});

  final DateTime Function() _now;

  static const _table = 'reminders';

  /// Keeps reminder notification IDs clear of adhan IDs (YYYYMMDD * 10 + n).
  static const notificationIdBase = 1000000000;

  final Database _db;

  Future<Reminder> add({
    required String title,
    required DateTime remindAt,
    ReminderRepeat repeat = ReminderRepeat.none,
  }) {
    return _db.transaction((txn) async {
      // The notification ID depends on the row ID, so it is set afterwards.
      final id = await txn.insert(_table, {
        ..._values(title, remindAt, repeat),
        'notification_id': 0,
        'created_at': isoLocal(_now()),
      });
      final notificationId = notificationIdBase + id;
      await txn.update(
        _table,
        {'notification_id': notificationId},
        where: 'id = ?',
        whereArgs: [id],
      );
      return Reminder(
        id: id,
        title: title,
        remindAt: remindAt,
        repeat: repeat,
        notificationId: notificationId,
      );
    });
  }

  /// Soonest first.
  Future<List<Reminder>> all() async {
    final rows = await _db.query(_table, orderBy: 'remind_at, id');
    return rows.map(Reminder.fromRow).toList();
  }

  Future<void> update(
    int id, {
    required String title,
    required DateTime remindAt,
    ReminderRepeat repeat = ReminderRepeat.none,
  }) => _db.update(
    _table,
    _values(title, remindAt, repeat),
    where: 'id = ?',
    whereArgs: [id],
  );

  Future<void> delete(int id) =>
      _db.delete(_table, where: 'id = ?', whereArgs: [id]);

  Map<String, Object?> _values(
    String title,
    DateTime remindAt,
    ReminderRepeat repeat,
  ) => {'title': title, 'remind_at': isoLocal(remindAt), 'repeat': repeat.name};
}
