import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:prayer_app/data/cleanup.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'test_db.dart';

/// "Now" for every test here, so the cutoff is 2026-12-21T15:00:00.
final now = DateTime(2026, 12, 24, 15);

void main() {
  late Database db;

  setUp(() async => db = await openTestDb());
  tearDown(() => db.close());

  Future<void> addTodo(String title, {String? completedAt}) =>
      db.insert('todos', {
        'title': title,
        'completed': completedAt == null ? 0 : 1,
        'created_at': '2026-01-01T00:00:00.000',
        'completed_at': completedAt,
      });

  Future<void> addReminder(String title, String remindAt, String repeat) =>
      db.insert('reminders', {
        'title': title,
        'remind_at': remindAt,
        'repeat': repeat,
        'notification_id': 0,
      });

  Future<List<Object?>> titles(String table) async => [
    for (final r in await db.query(table, orderBy: 'id')) r['title'],
  ];

  test('deletes completed tasks older than 3 days only', () async {
    await addTodo('done long ago', completedAt: '2026-12-10T08:00:00.000');
    await addTodo('just too old', completedAt: '2026-12-21T14:59:59.000');
    await addTodo('exactly 3 days', completedAt: '2026-12-21T15:00:00.000');
    await addTodo('done yesterday', completedAt: '2026-12-23T08:00:00.000');
    await addTodo('open and very old');

    await runCleanup(db, now: now);

    expect(await titles('todos'), [
      'exactly 3 days',
      'done yesterday',
      'open and very old',
    ]);
  });

  // The plan's old query compared against a date without a time, which left
  // records from the cutoff day behind and deleted only 1 of these 3.
  test(
    'deletes all 3 records around the cutoff date (old-query bug)',
    () async {
      await addTodo('day before', completedAt: '2026-12-20T10:00:00.000');
      await addTodo('cutoff midnight', completedAt: '2026-12-21T00:00:00.000');
      await addTodo('cutoff morning', completedAt: '2026-12-21T09:00:00.000');

      await runCleanup(db, now: now);

      expect(await titles('todos'), isEmpty);
    },
  );

  test('deletes old one-time reminders, keeps repeating ones', () async {
    await addReminder('old once', '2026-12-20T09:00:00.000', 'none');
    await addReminder('recent once', '2026-12-23T09:00:00.000', 'none');
    await addReminder('future once', '2026-12-30T09:00:00.000', 'none');
    await addReminder('old daily', '2026-01-01T09:00:00.000', 'daily');
    await addReminder('old weekly', '2026-01-01T09:00:00.000', 'weekly');

    await runCleanup(db, now: now);

    expect(await titles('reminders'), [
      'recent once',
      'future once',
      'old daily',
      'old weekly',
    ]);
  });

  test('never touches prayer_log, however old', () async {
    await db.insert('prayer_log', {'date': '2020-01-01', 'fajr': 1});
    await db.insert('prayer_log', {'date': '2026-12-20', 'isha': 2});

    await runCleanup(db, now: now);

    expect(await db.query('prayer_log'), hasLength(2));
  });

  test('no code in lib/ deletes from or drops prayer_log', () {
    final forbidden = RegExp(
      r'''(delete\w*\s*\(\s*['"]prayer_log|delete\s+from\s+prayer_log|drop\s+table\s+(if\s+exists\s+)?prayer_log|delete\w*\s*\(\s*[\w.]*prayerLog)''',
      caseSensitive: false,
    );
    final offenders = [
      for (final f in Directory('lib').listSync(recursive: true))
        if (f is File &&
            f.path.endsWith('.dart') &&
            forbidden.hasMatch(f.readAsStringSync()))
          f.path,
    ];

    expect(offenders, isEmpty);
  });
}
