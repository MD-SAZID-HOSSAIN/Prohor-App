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
  test('schema v1 has the three tables with the planned columns', () async {
    final db = await openTestDb();
    addTearDown(db.close);

    expect(await db.getVersion(), 1);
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
    ]);
    expect(await _columns(db, 'reminders'), [
      'id',
      'title',
      'remind_at',
      'repeat',
      'notification_id',
    ]);
  });

  // There is no version 2 yet. This proves that bumping the version runs
  // onUpgrade without recreating or emptying the tables.
  test('data written by v1 survives a version upgrade', () async {
    sqfliteFfiInit();
    final dir = await Directory.systemTemp.createTemp('prayer_db_test');
    addTearDown(() => dir.delete(recursive: true));
    final path = p.join(dir.path, 'upgrade.db');

    final v1 = await AppDatabase.open(factory: databaseFactoryFfi, path: path);
    await v1.insert('prayer_log', {'date': '2026-12-24', 'fajr': 1});
    await v1.insert('todos', {
      'title': 'keep me',
      'created_at': '2026-12-24T10:00:00.000',
    });
    await v1.close();

    final v2 = await AppDatabase.open(
      factory: databaseFactoryFfi,
      path: path,
      version: 2,
    );
    addTearDown(v2.close);

    expect(await v2.getVersion(), 2);
    expect((await v2.query('prayer_log')).single['fajr'], 1);
    expect((await v2.query('todos')).single['title'], 'keep me');
  });
}
