import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import 'dates.dart';
import 'models.dart';
import 'reminder_repository.dart';

const _app = 'prayer_app';
const _version = 1;

/// What an import added or changed.
typedef ImportSummary = ({int days, int tasks, int reminders});

String backupFileName(DateTime now) => 'prayer-backup-${dateKey(now)}.json';

/// Prayer marks, to-dos and reminders as one JSON text. Row IDs are left out,
/// because they are given again on import.
Future<String> exportBackup(
  DatabaseExecutor db, {
  required DateTime now,
}) async {
  List<Map<String, Object?>> without(
    List<Map<String, Object?>> rows,
    Set<String> columns,
  ) => [
    for (final row in rows)
      {
        for (final entry in row.entries)
          if (!columns.contains(entry.key)) entry.key: entry.value,
      },
  ];

  return const JsonEncoder.withIndent(' ').convert({
    'app': _app,
    'version': _version,
    'exported_at': isoLocal(now),
    'prayer_log': await db.query('prayer_log', orderBy: 'date'),
    'todos': without(await db.query('todos', orderBy: 'id'), {'id'}),
    'reminders': without(await db.query('reminders', orderBy: 'id'), {
      'id',
      'notification_id',
    }),
  });
}

/// Adds what is in [text] to what is already here. Nothing is removed, and a
/// prayer mark is only replaced by another mark. Throws a [FormatException],
/// having changed nothing, if the file is not a sound backup.
Future<ImportSummary> importBackup(Database db, String text) async {
  // Read and check everything before writing anything.
  final _Parsed parsed;
  try {
    parsed = _parse(text);
  } on FormatException {
    rethrow;
  } catch (error) {
    // A wrong type or a missing field.
    throw FormatException('Not a Prayer App backup: $error');
  }

  return db.transaction((txn) async {
    var days = 0;
    for (final row in parsed.days) {
      await txn.insert('prayer_log', {
        'date': row.date,
      }, conflictAlgorithm: ConflictAlgorithm.ignore);
      if (row.marks.isNotEmpty) {
        await txn.update(
          'prayer_log',
          row.marks,
          where: 'date = ?',
          whereArgs: [row.date],
        );
        days++;
      }
    }

    var tasks = 0;
    for (final todo in parsed.todos) {
      final same = await txn.query(
        'todos',
        where: 'title = ? AND created_at = ?',
        whereArgs: [todo['title'], todo['created_at']],
      );
      if (same.isNotEmpty) continue;
      await txn.insert('todos', todo);
      tasks++;
    }

    var reminders = 0;
    for (final reminder in parsed.reminders) {
      final same = await txn.query(
        'reminders',
        where: 'title = ? AND remind_at = ? AND repeat = ?',
        whereArgs: [
          reminder['title'],
          reminder['remind_at'],
          reminder['repeat'],
        ],
      );
      if (same.isNotEmpty) continue;
      final id = await txn.insert('reminders', {
        ...reminder,
        'notification_id': 0,
      });
      await txn.update(
        'reminders',
        {'notification_id': ReminderRepository.notificationIdBase + id},
        where: 'id = ?',
        whereArgs: [id],
      );
      reminders++;
    }
    return (days: days, tasks: tasks, reminders: reminders);
  });
}

typedef _Day = ({String date, Map<String, Object?> marks});
typedef _Parsed = ({
  List<_Day> days,
  List<Map<String, Object?>> todos,
  List<Map<String, Object?>> reminders,
});

_Parsed _parse(String text) {
  final json = jsonDecode(text) as Map<String, Object?>;
  if (json['app'] != _app || json['version'] != _version) {
    throw const FormatException('Not a Prayer App backup of this version');
  }
  List<Map<String, Object?>> rows(String table) =>
      (json[table] as List).cast<Map<String, Object?>>();

  // Times are compared as text, so they are written in the app's one format.
  String time(Object? value) => isoLocal(DateTime.parse(value as String));

  return (
    days: [
      for (final row in rows('prayer_log'))
        (date: _date(row['date'] as String), marks: _marks(row)),
    ],
    todos: [
      for (final row in rows('todos'))
        {
          'title': row['title'] as String,
          'completed': row['completed'] == 1 ? 1 : 0,
          'created_at': time(row['created_at']),
          'completed_at': row['completed'] == 1
              ? time(row['completed_at'])
              : null,
        },
    ],
    reminders: [
      for (final row in rows('reminders'))
        {
          'title': row['title'] as String,
          'remind_at': time(row['remind_at']),
          'repeat': _repeat(row['repeat'] as String),
        },
    ],
  );
}

String _date(String date) {
  if (dateKey(DateTime.parse(date)) != date) {
    throw FormatException('Not a date: $date');
  }
  return date;
}

/// Only the prayers that are marked.
Map<String, Object?> _marks(Map<String, Object?> row) {
  final marks = <String, Object?>{};
  for (final slot in PrayerSlot.values) {
    final code = row[slot.name];
    if (code == null) continue;
    if (PrayerStatus.fromCode(code as int) == null) {
      throw FormatException('Unknown mark: $code');
    }
    marks[slot.name] = code;
  }
  return marks;
}

String _repeat(String name) {
  if (!ReminderRepeat.values.any((r) => r.name == name)) {
    throw FormatException('Unknown repeat: $name');
  }
  return name;
}
