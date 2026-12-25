import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:prayer_app/data/backup.dart';
import 'package:prayer_app/data/due.dart';
import 'package:prayer_app/data/event_repository.dart';
import 'package:prayer_app/data/expense_repository.dart';
import 'package:prayer_app/data/models.dart';
import 'package:prayer_app/data/prayer_log_repository.dart';
import 'package:prayer_app/data/reminder_repository.dart';
import 'package:prayer_app/data/todo_repository.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'events_test.dart' show dec, trip;
import 'expense_test.dart' show spend;
import 'test_db.dart';

void main() {
  late Database db;
  final now = DateTime(2026, 12, 25, 21);
  final day = DateTime(2026, 12, 24);

  setUp(() async => db = await openTestDb());
  tearDown(() => db.close());

  Future<void> fill(Database db) async {
    await PrayerLogRepository(db)
        .setStatus(day, PrayerSlot.fajr, PrayerStatus.prayed);
    final todos = TodoRepository(db, now: () => DateTime(2026, 12, 24, 9));
    await todos.add('open', due: Due.month(DateTime(2027, 3)));
    await todos.setCompleted(await todos.add('done'), true);
    await ReminderRepository(db).add(
      title: 'call',
      remindAt: DateTime(2026, 12, 26, 8),
      repeat: ReminderRepeat.weekly,
    );
  }

  Future<List<Object>> contents(Database db) async => [
    await db.query('prayer_log', orderBy: 'date'),
    await db.query('todos', orderBy: 'title'),
    await db.query('reminders', orderBy: 'title'),
    await db.query('expenses', orderBy: 'id'),
  ];

  String backupWith({
    List<Object> log = const [],
    List<Object> todos = const [],
    List<Object> reminders = const [],
  }) => jsonEncode({
    'app': 'prayer_app',
    'version': 1,
    'prayer_log': log,
    'todos': todos,
    'reminders': reminders,
  });

  test('the file is named after the date', () {
    expect(backupFileName(now), 'prayer-backup-2026-12-25.json');
  });

  test('export then import into an empty app brings everything back', () async {
    await fill(db);
    final expected = await contents(db);
    final file = await exportBackup(db, now: now);
    await db.close();

    db = await openTestDb();
    final summary = await importBackup(db, file);

    expect(await contents(db), expected);
    expect(summary, (days: 1, tasks: 2, reminders: 1, expenses: 0, events: 0));
  });

  test('importing the same file twice adds nothing twice', () async {
    await fill(db);
    final file = await exportBackup(db, now: now);
    final expected = await contents(db);

    final summary = await importBackup(db, file);

    expect(await contents(db), expected);
    expect((summary.tasks, summary.reminders), (0, 0));
  });

  test('marks are merged: the file wins, but never clears a mark', () async {
    final log = PrayerLogRepository(db);
    await log.setStatus(day, PrayerSlot.fajr, PrayerStatus.prayed);
    await log.setStatus(day, PrayerSlot.dhuhr, PrayerStatus.prayed);

    await importBackup(
      db,
      backupWith(
        log: [
          {'date': '2026-12-24', 'dhuhr': 2, 'asr': 1, 'fajr': null},
        ],
      ),
    );

    expect(await log.getDay(day), {
      PrayerSlot.fajr: PrayerStatus.prayed,
      PrayerSlot.dhuhr: PrayerStatus.missed,
      PrayerSlot.asr: PrayerStatus.prayed,
    });
  });

  test('times are stored in the one format the app compares', () async {
    await importBackup(
      db,
      backupWith(
        todos: [
          {
            'title': 't',
            'completed': 1,
            'created_at': '2026-12-20 10:00',
            'completed_at': '2026-12-21 10:00',
          },
        ],
      ),
    );

    final row = (await db.query('todos')).single;
    expect(row['created_at'], '2026-12-20T10:00:00.000');
    expect(row['completed_at'], '2026-12-21T10:00:00.000');
  });

  test('a broken file changes nothing', () async {
    final goodDay = {'date': '2026-12-24', 'fajr': 1};
    final broken = [
      'not json',
      '[]',
      jsonEncode({'app': 'other', 'version': 1}),
      jsonEncode({'app': 'prayer_app', 'version': 2}),
      backupWith(
        log: [
          goodDay,
          {'date': '24/12/2026'},
        ],
      ),
      backupWith(
        log: [
          {'date': '2026-12-24', 'fajr': 7},
        ],
      ),
      backupWith(
        log: [goodDay],
        reminders: [
          {'title': 'x', 'remind_at': '2026-12-26T08:00', 'repeat': 'yearly'},
        ],
      ),
      backupWith(
        log: [goodDay],
        todos: [
          {'title': 'no dates'},
        ],
      ),
    ];

    for (final file in broken) {
      await expectLater(
        importBackup(db, file),
        throwsFormatException,
        reason: file,
      );
    }

    expect(await contents(db), [isEmpty, isEmpty, isEmpty, isEmpty]);
  });

  test('a task keeps its due date, and old files have none', () async {
    Map<String, Object?> task(String title, [Map<String, Object?>? due]) => {
      'title': title,
      'completed': 0,
      'created_at': '2026-12-20T10:00:00.000',
      ...?due,
    };

    await importBackup(
      db,
      backupWith(
        todos: [
          task('old file'),
          task('planned', {'period': 'week', 'due_date': '2027-01-01'}),
        ],
      ),
    );

    final rows = await db.query('todos', orderBy: 'title');
    expect(
      [for (final r in rows) (r['period'], r['due_date'])],
      [(null, null), ('week', '2027-01-01')],
    );
  });

  test('a half or unknown due date is refused', () async {
    for (final due in [
      {'period': 'week'},
      {'due_date': '2027-01-01'},
      {'period': 'year', 'due_date': '2027-01-01'},
      {'period': 'day', 'due_date': 'tomorrow'},
    ]) {
      await expectLater(
        importBackup(
          db,
          backupWith(
            todos: [
              {
                'title': 't',
                'completed': 0,
                'created_at': '2026-12-20T10:00:00.000',
                ...due,
              },
            ],
          ),
        ),
        throwsFormatException,
        reason: '$due',
      );
    }
    expect(await db.query('todos'), isEmpty);
  });

  test('expenses and budgets travel with the file', () async {
    var time = DateTime(2026, 12, 25, 9);
    final repo = ExpenseRepository(db, now: () => time);
    // The same thing bought twice in a day is two expenses.
    await repo.add(spend(60, item: 'Rickshaw'));
    time = DateTime(2026, 12, 25, 18);
    await repo.add(spend(60, item: 'Rickshaw'));
    final file = await exportBackup(db, now: now, budgets: {'2026-12': 500000});
    final expected = await db.query('expenses', orderBy: 'id');
    await db.close();

    db = await openTestDb();
    final first = await importBackup(db, file);
    final second = await importBackup(db, file);

    expect(await db.query('expenses', orderBy: 'id'), expected);
    expect((first.expenses, second.expenses), (2, 0));
    expect(backupBudgets(file), {'2026-12': 500000});
    expect(backupBudgets(backupWith()), isEmpty);
  });

  test('a bad expense or budget refuses the whole file', () async {
    Map<String, Object?> expense(Map<String, Object?> change) => {
      'item': '',
      'category': 'food',
      'price_paisa': 100,
      'quantity_hundredths': 100,
      'spent_on': '2026-12-25',
      'created_at': '2026-12-25T10:00:00.000',
      ...change,
    };
    String file(Map<String, Object?> extra) => jsonEncode({
      'app': 'prayer_app',
      'version': 1,
      'prayer_log': [
        {'date': '2026-12-24', 'fajr': 1},
      ],
      'todos': <Object>[],
      'reminders': <Object>[],
      ...extra,
    });

    for (final extra in <Map<String, Object?>>[
      {
        'expenses': [
          expense({'category': 'fun'}),
        ],
      },
      {
        'expenses': [
          expense({'price_paisa': -1}),
        ],
      },
      {
        'expenses': [
          expense({'spent_on': '25/12/2026'}),
        ],
      },
      {
        'budgets': {'December': 100},
      },
    ]) {
      await expectLater(
        importBackup(db, file(extra)),
        throwsFormatException,
        reason: '$extra',
      );
    }
    expect(await contents(db), [isEmpty, isEmpty, isEmpty, isEmpty]);
  });

  test('events come back with their expenses still in them', () async {
    var time = DateTime(2026, 12, 25, 9);
    final events = EventRepository(db, now: () => time);
    final expenses = ExpenseRepository(db, now: () => time);
    // Something else first, so that the new IDs differ from the old ones.
    final gone = await events.add(trip(dec(1), null, 'gone'));
    await events.delete(gone);
    time = DateTime(2026, 12, 25, 10);
    final id = await events.add(trip(dec(1), dec(3), 'Sylhet', 500000, false));
    await expenses.add(spend(60, on: dec(2), eventId: id));
    final file = await exportBackup(db, now: now);
    await db.close();

    db = await openTestDb();
    final first = await importBackup(db, file);
    final second = await importBackup(db, file);

    final event = (await EventRepository(db).all()).single;
    expect((event.name, event.budgetPaisa), ('Sylhet', 500000));
    expect((await ExpenseRepository(db).all()).single.eventId, event.id);
    expect((first.events, second.events, second.expenses), (1, 0, 0));
  });

  test('an expense pointing at a missing event refuses the file', () async {
    final file = jsonEncode({
      'app': 'prayer_app',
      'version': 1,
      'prayer_log': <Object>[],
      'todos': <Object>[],
      'reminders': <Object>[],
      'expenses': [
        {
          'item': '',
          'category': 'food',
          'price_paisa': 100,
          'quantity_hundredths': 100,
          'spent_on': '2026-12-25',
          'created_at': '2026-12-25T10:00:00.000',
          'event': '2026-12-01T00:00:00.000',
        },
      ],
    });

    await expectLater(importBackup(db, file), throwsFormatException);
    expect(await db.query('expenses'), isEmpty);
  });

  test('a task keeps its description, and old files have none', () async {
    Map<String, Object?> task(String title, [Map<String, Object?>? more]) => {
      'title': title,
      'completed': 0,
      'created_at': '2026-12-20T10:00:00.000',
      ...?more,
    };

    await importBackup(
      db,
      backupWith(
        todos: [
          task('a'),
          task('b', {'note': 'details'}),
        ],
      ),
    );

    final rows = await db.query('todos', orderBy: 'title');
    expect([for (final r in rows) r['note']], [null, 'details']);
    final file = await exportBackup(db, now: now);
    expect(file, contains('"note": "details"'));
  });

  test('what was edited since the export is not added again', () async {
    var time = DateTime(2026, 12, 25, 9);
    DateTime tick() => time = time.add(const Duration(minutes: 1));
    final todos = TodoRepository(db, now: tick);
    final reminders = ReminderRepository(db, now: tick);
    final events = EventRepository(db, now: tick);
    final expenses = ExpenseRepository(db, now: tick);
    final task = await todos.add('Buy rice');
    final reminder = await reminders.add(
      title: 'call',
      remindAt: DateTime(2026, 12, 26, 8),
      repeat: ReminderRepeat.daily,
    );
    final event = await events.add(trip(dec(25), null, 'Fair'));
    final cost = await expenses.add(spend(1000, eventId: event));
    final file = await exportBackup(db, now: now);

    await todos.rename(task, 'Buy 5 kg rice');
    await reminders.update(
      reminder.id,
      title: 'call home',
      remindAt: DateTime(2026, 12, 27, 9),
      repeat: ReminderRepeat.daily,
    );
    await events.update(event, trip(dec(25), null, 'Book fair'));
    await expenses.update(cost, spend(1200, eventId: event));
    final added = await importBackup(db, file);

    expect(added, (days: 0, tasks: 0, reminders: 0, expenses: 0, events: 0));
    expect((await todos.all()).single.title, 'Buy 5 kg rice');
    expect((await reminders.all()).single.title, 'call home');
    expect((await events.all()).single.name, 'Book fair');
    expect((await expenses.all()).single.totalPaisa, 120000);
  });

  test('a reminder from an older file is still added only once', () async {
    final file = backupWith(
      reminders: [
        {
          'title': 'call',
          'remind_at': '2026-12-26T08:00:00.000',
          'repeat': 'daily',
        },
      ],
    );

    await importBackup(db, file);
    final second = await importBackup(db, file);

    expect(second.reminders, 0);
    expect((await db.query('reminders')).single['created_at'], isNotNull);
  });

  Future<(EventRepository, ExpenseRepository, int, int, String)> fair() async {
    final events = EventRepository(db);
    final expenses = ExpenseRepository(db);
    final event = await events.add(trip(dec(25), null, 'Fair', null, false));
    final cost = await expenses.add(spend(500, eventId: event));
    return (events, expenses, event, cost, await exportBackup(db, now: now));
  }

  test('a deleted event comes back with its costs in it', () async {
    final (events, expenses, event, _, file) = await fair();
    await events.delete(event);

    final added = await importBackup(db, file);

    final back = (await events.all()).single;
    expect((await expenses.all()).single.eventId, back.id);
    expect((added.events, added.expenses), (1, 0));
  });

  test('a cost taken out of an event that is still here stays out', () async {
    final (_, expenses, _, cost, file) = await fair();
    await expenses.update(cost, spend(500));

    await importBackup(db, file);

    expect((await expenses.all()).single.eventId, isNull);
  });
}
