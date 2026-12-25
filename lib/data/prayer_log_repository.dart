import 'package:sqflite/sqflite.dart';

import 'dates.dart';
import 'models.dart';

/// Reads and writes prayer marks. There is deliberately no way to delete them.
class PrayerLogRepository {
  PrayerLogRepository(this._db);

  static const _table = 'prayer_log';
  final Database _db;

  /// The marked prayers of [day]. A missing entry means "not marked".
  Future<Map<PrayerSlot, PrayerStatus>> getDay(DateTime day) async {
    final rows = await _db.query(
      _table,
      where: 'date = ?',
      whereArgs: [dateKey(day)],
    );
    return rows.isEmpty ? {} : _marks(rows.single);
  }

  /// Days with at least one mark between [from] and [to], both included,
  /// keyed by 'YYYY-MM-DD' in date order.
  Future<Map<String, Map<PrayerSlot, PrayerStatus>>> getRange(
    DateTime from,
    DateTime to,
  ) async {
    final rows = await _db.query(
      _table,
      where: 'date BETWEEN ? AND ?',
      whereArgs: [dateKey(from), dateKey(to)],
      orderBy: 'date',
    );
    return {
      for (final row in rows)
        if (_marks(row) case final marks when marks.isNotEmpty)
          row['date'] as String: marks,
    };
  }

  /// Marks one prayer. A null [status] clears the mark.
  Future<void> setStatus(
    DateTime day,
    PrayerSlot slot,
    PrayerStatus? status,
  ) async {
    final date = dateKey(day);
    // Insert then update, because SQLite on older Android has no UPSERT.
    await _db.transaction((txn) async {
      await txn.insert(_table, {
        'date': date,
      }, conflictAlgorithm: ConflictAlgorithm.ignore);
      await txn.update(
        _table,
        {slot.name: status?.code},
        where: 'date = ?',
        whereArgs: [date],
      );
    });
  }

  Map<PrayerSlot, PrayerStatus> _marks(Map<String, Object?> row) => {
    for (final slot in PrayerSlot.values)
      slot: ?PrayerStatus.fromCode(row[slot.name] as int?),
  };
}
