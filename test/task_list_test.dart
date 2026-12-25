import 'package:flutter_test/flutter_test.dart';
import 'package:prayer_app/data/todo_repository.dart';
import 'package:prayer_app/task_list.dart';
import 'package:sqflite/sqflite.dart';

import 'data/test_db.dart';

void main() {
  late Database db;
  late TaskList tasks;

  setUp(() async {
    db = await openTestDb();
    tasks = TaskList(TodoRepository(db));
    await tasks.load();
  });
  tearDown(() => db.close());

  List<String> titles() => [for (final t in tasks.todos!) t.title];

  test('adding trims the title and shows the task', () async {
    var changes = 0;
    tasks.addListener(() => changes++);

    await tasks.add('  Read Quran  ');

    expect(titles(), ['Read Quran']);
    expect(changes, 1);
  });

  test('a blank title adds nothing and renames nothing', () async {
    await tasks.add('keep');

    await tasks.add('   ');
    await tasks.rename(tasks.todos!.single.id, '  ');

    expect(titles(), ['keep']);
  });

  test('rename, complete, undo and delete are saved', () async {
    await tasks.add('a');
    final id = tasks.todos!.single.id;

    await tasks.rename(id, ' b ');
    expect(titles(), ['b']);

    await tasks.setCompleted(id, true);
    expect(tasks.todos!.single.completed, isTrue);

    await tasks.setCompleted(id, false);
    expect((await db.query('todos')).single['completed_at'], isNull);

    await tasks.delete(id);
    expect(tasks.todos, isEmpty);
  });
}
