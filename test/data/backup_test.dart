import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:prayer_app/data/backup.dart';
import 'package:prayer_app/data/models.dart';
import 'package:prayer_app/data/prayer_log_repository.dart';
import 'package:prayer_app/data/reminder_repository.dart';
import 'package:prayer_app/data/todo_repository.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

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
    await todos.add('open');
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
    expect(summary, (days: 1, tasks: 2, reminders: 1));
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

    expect(await contents(db), [isEmpty, isEmpty, isEmpty]);
  });
}
