import 'package:flutter_test/flutter_test.dart';
import 'package:prayer_app/data/todo_repository.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'test_db.dart';

void main() {
  late Database db;
  late TodoRepository repo;
  var clock = DateTime(2026, 12, 24, 10);

  setUp(() async {
    clock = DateTime(2026, 12, 24, 10);
    db = await openTestDb();
    repo = TodoRepository(db, now: () => clock);
  });
  tearDown(() => db.close());

  test('a new task is open and has a local ISO creation time', () async {
    await repo.add('Read Quran');

    final todo = (await repo.all()).single;
    expect(todo.title, 'Read Quran');
    expect(todo.completed, isFalse);
    expect(todo.completedAt, isNull);
    expect(
      (await db.query('todos')).single['created_at'],
      '2026-12-24T10:00:00.000',
    );
  });

  test('completing records the time', () async {
    final id = await repo.add('task');
    clock = DateTime(2026, 12, 24, 18, 45);

    await repo.setCompleted(id, true);

    final todo = (await repo.all()).single;
    expect(todo.completed, isTrue);
    expect(todo.completedAt, DateTime(2026, 12, 24, 18, 45));
  });

  test('un-completing sets completed_at to NULL and keeps the task', () async {
    final id = await repo.add('task');
    await repo.setCompleted(id, true);

    await repo.setCompleted(id, false);

    final row = (await db.query('todos')).single;
    expect(row['completed'], 0);
    expect(row['completed_at'], isNull);
  });

  test('open tasks are listed before completed ones', () async {
    final first = await repo.add('first');
    clock = DateTime(2026, 12, 24, 11);
    await repo.add('second');
    await repo.setCompleted(first, true);

    expect([for (final t in await repo.all()) t.title], ['second', 'first']);
  });

  test('rename and delete affect only the chosen task', () async {
    final a = await repo.add('a');
    final b = await repo.add('b');

    await repo.rename(a, 'a2');
    await repo.delete(b);

    expect([for (final t in await repo.all()) t.title], ['a2']);
  });
}
