import 'package:flutter_test/flutter_test.dart';
import 'package:prayer_app/data/models.dart';
import 'package:prayer_app/data/reminder_repository.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'test_db.dart';

void main() {
  late Database db;
  late ReminderRepository repo;
  final at = DateTime(2026, 12, 25, 9, 30);

  setUp(() async {
    db = await openTestDb();
    repo = ReminderRepository(db);
  });
  tearDown(() => db.close());

  test(
    'add saves the reminder with notification_id = 1000000000 + id',
    () async {
      final saved = await repo.add(title: 'Call home', remindAt: at);

      expect(saved.notificationId, 1000000000 + saved.id);
      final row = (await db.query('reminders')).single;
      expect(row['notification_id'], 1000000000 + saved.id);
      expect(row['remind_at'], '2026-12-25T09:30:00.000');
      expect(row['repeat'], 'none');
    },
  );

  test('update changes fields and keeps the notification id', () async {
    final saved = await repo.add(title: 'old', remindAt: at);

    await repo.update(
      saved.id,
      title: 'new',
      remindAt: DateTime(2026, 12, 26, 7),
      repeat: ReminderRepeat.weekly,
    );

    final updated = (await repo.all()).single;
    expect(updated.title, 'new');
    expect(updated.remindAt, DateTime(2026, 12, 26, 7));
    expect(updated.repeat, ReminderRepeat.weekly);
    expect(updated.notificationId, saved.notificationId);
  });

  test('all() is ordered by time and delete removes one', () async {
    await repo.add(title: 'later', remindAt: DateTime(2026, 12, 27));
    final sooner = await repo.add(title: 'sooner', remindAt: at);

    expect([for (final r in await repo.all()) r.title], ['sooner', 'later']);

    await repo.delete(sooner.id);
    expect([for (final r in await repo.all()) r.title], ['later']);
  });
}
