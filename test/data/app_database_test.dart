import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:prayer_app/data/app_database.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'test_db.dart';

Future<List<String>> _columns(Database db, String table) async {
  final rows = await db.rawQuery('PRAGMA table_info($table)');
  return [for (final r in rows) r['name'] as String];
}

void main() {
  test('schema v6 has the three tables with the planned columns', () async {
    final db = await openTestDb();
    addTearDown(db.close);

    expect(await db.getVersion(), 6);
    expect(await _columns(db, 'prayer_log'), [
      'date',
      'fajr',
      'dhuhr',
      'asr',
      'maghrib',
      'isha',
      'witr',
    ]);
    expect(await _columns(db, 'todos'), [
      'id',
      'title',
      'completed',
      'created_at',
      'completed_at',
      'period',
      'due_date',
      'note',
    ]);
    expect(await _columns(db, 'reminders'), [
      'id',
      'title',
      'remind_at',
      'repeat',
      'notification_id',
      'created_at',
    ]);
  });

  test('a version 1 database is upgraded and keeps its data', () async {
    sqfliteFfiInit();
    final dir = await Directory.systemTemp.createTemp('prayer_db_test');
    addTearDown(() => dir.delete(recursive: true));
    final path = p.join(dir.path, 'upgrade.db');

    // The todos table exactly as version 1 created it.
    final v1 = await databaseFactoryFfi.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 1,
        onCreate: (db, _) async {
          await db.execute(
            'CREATE TABLE prayer_log (date TEXT PRIMARY KEY, fajr INTEGER)',
          );
          await db.execute('''
            CREATE TABLE todos (
              id           INTEGER PRIMARY KEY AUTOINCREMENT,
              title        TEXT NOT NULL,
              completed    INTEGER NOT NULL DEFAULT 0,
              created_at   TEXT NOT NULL,
              completed_at TEXT
            )
          ''');
          await db.execute(
            'CREATE TABLE reminders (id INTEGER PRIMARY KEY, title TEXT, '
            'remind_at TEXT, repeat TEXT, notification_id INTEGER)',
          );
        },
      ),
    );
    await v1.insert('prayer_log', {'date': '2026-12-24', 'fajr': 1});
    await v1.insert('todos', {
      'title': 'keep me',
      'created_at': '2026-12-24T10:00:00.000',
    });
    await v1.close();

    final v2 = await AppDatabase.open(factory: databaseFactoryFfi, path: path);
    addTearDown(v2.close);

    expect(await v2.getVersion(), 6);
    expect(await v2.query('expenses'), isEmpty);
    expect((await v2.query('prayer_log')).single['fajr'], 1);
    final todo = (await v2.query('todos')).single;
    expect(todo['title'], 'keep me');
    expect((todo['period'], todo['due_date']), (null, null));
  });

  test('a version 2 database, as on the phone, gains expenses', () async {
    sqfliteFfiInit();
    final dir = await Directory.systemTemp.createTemp('prayer_db_test');
    addTearDown(() => dir.delete(recursive: true));
    final path = p.join(dir.path, 'v2.db');
    final old = await databaseFactoryFfi.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 2,
        onCreate: (db, _) async {
          await db.execute(
            'CREATE TABLE todos (id INTEGER PRIMARY KEY, title TEXT, '
            'period TEXT, due_date TEXT)',
          );
          await db.execute(
            'CREATE TABLE reminders (id INTEGER PRIMARY KEY, title TEXT)',
          );
        },
      ),
    );
    await old.insert('todos', {
      'title': 'keep me',
      'period': 'day',
      'due_date': '2026-12-26',
    });
    await old.close();

    final db = await AppDatabase.open(factory: databaseFactoryFfi, path: path);
    addTearDown(db.close);

    expect((await db.query('todos')).single['due_date'], '2026-12-26');
    expect(await _columns(db, 'expenses'), [
      'id',
      'item',
      'category',
      'price_paisa',
      'quantity_hundredths',
      'spent_on',
      'created_at',
      'event_id',
    ]);
  });

  test('a version 3 database, as on the phone, gains events', () async {
    sqfliteFfiInit();
    final dir = await Directory.systemTemp.createTemp('prayer_db_test');
    addTearDown(() => dir.delete(recursive: true));
    final path = p.join(dir.path, 'v3.db');
    final old = await databaseFactoryFfi.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 3,
        onCreate: (db, _) async {
          await db.execute('CREATE TABLE todos (id INTEGER PRIMARY KEY)');
          await db.execute(
            'CREATE TABLE expenses (id INTEGER PRIMARY KEY, item TEXT)',
          );
          await db.execute(
            'CREATE TABLE reminders (id INTEGER PRIMARY KEY, title TEXT)',
          );
        },
      ),
    );
    await old.insert('expenses', {'item': 'keep me'});
    await old.close();

    final db = await AppDatabase.open(factory: databaseFactoryFfi, path: path);
    addTearDown(db.close);

    final expense = (await db.query('expenses')).single;
    expect((expense['item'], expense['event_id']), ('keep me', null));
    expect(await _columns(db, 'events'), [
      'id',
      'name',
      'start_date',
      'end_date',
      'budget_paisa',
      'counts_in_month',
      'created_at',
    ]);
  });

  test('a version 4 database, as on the phone, gains task notes', () async {
    sqfliteFfiInit();
    final dir = await Directory.systemTemp.createTemp('prayer_db_test');
    addTearDown(() => dir.delete(recursive: true));
    final path = p.join(dir.path, 'v4.db');
    final old = await databaseFactoryFfi.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 4,
        onCreate: (db, _) async {
          await db.execute(
            'CREATE TABLE todos (id INTEGER PRIMARY KEY, title TEXT)',
          );
          await db.execute(
            'CREATE TABLE reminders (id INTEGER PRIMARY KEY, title TEXT)',
          );
        },
      ),
    );
    await old.insert('todos', {'title': 'keep me'});
    await old.close();

    final db = await AppDatabase.open(factory: databaseFactoryFfi, path: path);
    addTearDown(db.close);

    final todo = (await db.query('todos')).single;
    expect((todo['title'], todo['note']), ('keep me', null));
  });

  test('a version 5 database, as on the phone, dates its reminders', () async {
    sqfliteFfiInit();
    final dir = await Directory.systemTemp.createTemp('prayer_db_test');
    addTearDown(() => dir.delete(recursive: true));
    final path = p.join(dir.path, 'v5.db');
    final old = await databaseFactoryFfi.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 5,
        onCreate: (db, _) async {
          await db.execute(
            'CREATE TABLE reminders (id INTEGER PRIMARY KEY, title TEXT)',
          );
        },
      ),
    );
    await old.insert('reminders', {'title': 'a'});
    await old.insert('reminders', {'title': 'b'});
    await old.close();

    final db = await AppDatabase.open(factory: databaseFactoryFfi, path: path);
    addTearDown(db.close);

    final rows = await db.query('reminders', orderBy: 'id');
    expect([for (final r in rows) r['title']], ['a', 'b']);
    final times = [for (final r in rows) r['created_at'] as String];
    expect(times.map(DateTime.parse).toSet(), hasLength(2));
  });
}
