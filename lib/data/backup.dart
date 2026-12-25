import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import 'dates.dart';
import 'due.dart';
import 'models.dart';
import 'reminder_repository.dart';

const _app = 'prayer_app';
const _version = 1;

/// What an import added or changed.
typedef ImportSummary = ({
  int days,
  int tasks,
  int reminders,
  int expenses,
  int events,
});

String backupFileName(DateTime now) => 'prayer-backup-${dateKey(now)}.json';

/// Prayer marks, to-dos, reminders, expenses, events and budgets as one JSON
/// text. Row IDs are left out, because they are given again on import; an
/// expense names its event by the time that was created.
Future<String> exportBackup(
  DatabaseExecutor db, {
  required DateTime now,
  Map<String, int> budgets = const {},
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

  final events = await db.query('events', orderBy: 'id');
  final eventKeys = {for (final e in events) e['id']: e['created_at']};
  final expenses = [
    for (final row in await db.query('expenses', orderBy: 'id'))
      {
        for (final entry in row.entries)
          if (entry.key != 'id' && entry.key != 'event_id')
            entry.key: entry.value,
        'event': ?eventKeys[row['event_id']],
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
    'events': without(events, {'id'}),
    'expenses': expenses,
    'budgets': budgets,
  });
}

/// The budgets in [text], which [importBackup] has already accepted. They are
/// kept outside the database.
Map<String, int> backupBudgets(String text) => _parse(text).budgets;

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
    throw FormatException('Not a Prohor backup: $error');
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
      if (await _find(txn, 'todos', todo, parsed.todos, ['title']) != null) {
        continue;
      }
      await txn.insert('todos', todo);
      tasks++;
    }

    var reminders = 0;
    for (final reminder in parsed.reminders) {
      final known =
          reminder['created_at'] != null &&
          await _find(txn, 'reminders', reminder, parsed.reminders, [
                'title',
              ]) !=
              null;
      // Older files have no creation time, and one typed again after being
      // deleted has a new one: an identical reminder is the same one.
      final same = await txn.query(
        'reminders',
        where: 'title = ? AND remind_at = ? AND repeat = ?',
        whereArgs: [
          reminder['title'],
          reminder['remind_at'],
          reminder['repeat'],
        ],
      );
      if (known || same.isNotEmpty) continue;
      final id = await txn.insert('reminders', {
        ...reminder,
        'created_at': reminder['created_at'] ?? isoLocal(DateTime.now()),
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

    var events = 0;
    // The ID each event has here, by the time it was created.
    final eventIds = <Object?, int>{};
    // Events that were gone and are brought back by this import.
    final restored = <int>{};
    for (final event in parsed.events) {
      final here = await _find(txn, 'events', event, parsed.events, ['name']);
      if (here == null) {
        final id = await txn.insert('events', event);
        eventIds[event['created_at']] = id;
        restored.add(id);
        events++;
      } else {
        eventIds[event['created_at']] = here['id'] as int;
      }
    }

    var expenses = 0;
    for (final row in parsed.expenses) {
      final here = await _find(txn, 'expenses', row, parsed.expenses, [
        'price_paisa',
        'item',
      ]);
      if (here != null) {
        // A restored event gets back the costs that stayed behind it.
        final event = eventIds[row['event']];
        if (restored.contains(event) && here['event_id'] == null) {
          await txn.update(
            'expenses',
            {'event_id': event},
            where: 'id = ?',
            whereArgs: [here['id']],
          );
        }
        continue;
      }
      final expense = {...row}..remove('event');
      if (row['event'] != null) expense['event_id'] = eventIds[row['event']];
      await txn.insert('expenses', expense);
      expenses++;
    }
    return (
      days: days,
      tasks: tasks,
      reminders: reminders,
      expenses: expenses,
      events: events,
    );
  });
}

/// The row of [table] that [item] from a backup already is, or null. An item
/// is known by the moment it was added, which editing does not change. Should
/// two share a moment, the [named] columns tell them apart.
Future<Map<String, Object?>?> _find(
  Transaction txn,
  String table,
  Map<String, Object?> item,
  List<Map<String, Object?>> inFile,
  List<String> named,
) async {
  final moment = item['created_at'];
  final same = await txn.query(
    table,
    where: 'created_at = ?',
    whereArgs: [moment],
  );
  final shared =
      same.length > 1 ||
      inFile.where((other) => other['created_at'] == moment).length > 1;
  return same
      .where((row) => !shared || named.every((c) => row[c] == item[c]))
      .firstOrNull;
}

typedef _Day = ({String date, Map<String, Object?> marks});
typedef _Parsed = ({
  List<_Day> days,
  List<Map<String, Object?>> todos,
  List<Map<String, Object?>> reminders,
  List<Map<String, Object?>> expenses,
  List<Map<String, Object?>> events,
  Map<String, int> budgets,
});

_Parsed _parse(String text) {
  final json = jsonDecode(text) as Map<String, Object?>;
  if (json['app'] != _app || json['version'] != _version) {
    throw const FormatException('Not a Prohor backup of this version');
  }
  List<Map<String, Object?>> rows(String table) =>
      (json[table] as List).cast<Map<String, Object?>>();
  // Files made before there were expenses have neither of these.
  final expenses = json.containsKey('expenses')
      ? rows('expenses')
      : <Map<String, Object?>>[];
  final budgets = json['budgets'] as Map<String, Object?>? ?? const {};
  final events = [
    for (final row in json.containsKey('events') ? rows('events') : [])
      {
        'name': row['name'] as String,
        'start_date': _date(row['start_date'] as String),
        'end_date': _date(row['end_date'] as String),
        'budget_paisa': row['budget_paisa'] == null
            ? null
            : _amount(row['budget_paisa']),
        'counts_in_month': row['counts_in_month'] == 0 ? 0 : 1,
        'created_at': isoLocal(DateTime.parse(row['created_at'] as String)),
      },
  ];
  final eventKeys = {for (final e in events) e['created_at']};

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
          ..._due(row),
          'note': row['note'] as String?,
        },
    ],
    reminders: [
      for (final row in rows('reminders'))
        {
          'title': row['title'] as String,
          'remind_at': time(row['remind_at']),
          'repeat': _repeat(row['repeat'] as String),
          'created_at': row['created_at'] == null
              ? null
              : time(row['created_at']),
        },
    ],
    expenses: [
      for (final row in expenses)
        {
          'item': row['item'] as String,
          'category': ExpenseCategory.values
              .byName(row['category'] as String)
              .name,
          'price_paisa': _amount(row['price_paisa']),
          'quantity_hundredths': _amount(row['quantity_hundredths']),
          'spent_on': _date(row['spent_on'] as String),
          'created_at': time(row['created_at']),
          if (row['event'] != null)
            'event': _known(time(row['event']), eventKeys),
        },
    ],
    events: events,
    budgets: {
      for (final entry in budgets.entries)
        _month(entry.key): entry.value == 0 ? 0 : _amount(entry.value),
    },
  );
}

String _known(String event, Set<Object?> events) {
  if (!events.contains(event)) {
    throw FormatException('An expense names a missing event: $event');
  }
  return event;
}

int _amount(Object? value) {
  if (value is! int || value <= 0) {
    throw FormatException('Not an amount: $value');
  }
  return value;
}

String _month(String month) {
  if (!RegExp(r'^\d{4}-(0[1-9]|1[0-2])$').hasMatch(month)) {
    throw FormatException('Not a month: $month');
  }
  return month;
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

/// Both or neither. Files made before tasks had dates have neither.
Map<String, Object?> _due(Map<String, Object?> row) {
  final period = row['period'] as String?;
  final date = row['due_date'] as String?;
  if ((period == null) != (date == null) ||
      (period != null && !DuePeriod.values.any((p) => p.name == period))) {
    throw FormatException('Unknown due date: $period $date');
  }
  return {'period': period, 'due_date': date == null ? null : _date(date)};
}

String _repeat(String name) {
  if (!ReminderRepeat.values.any((r) => r.name == name)) {
    throw FormatException('Unknown repeat: $name');
  }
  return name;
}
