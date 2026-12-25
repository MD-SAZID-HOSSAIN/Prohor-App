import 'package:flutter_test/flutter_test.dart';
import 'package:prayer_app/data/models.dart';
import 'package:prayer_app/data/reminder_repository.dart';
import 'package:prayer_app/reminder_list.dart';
import 'package:sqflite/sqflite.dart';

import 'data/test_db.dart';

void main() {
  // Friday 25 December 2026, 10:00.
  final now = DateTime(2026, 12, 25, 10);

  DateTime at(
    ReminderRepeat repeat, {
    DateTime? date,
    int hour = 11,
    int weekday = DateTime.friday,
  }) => remindAtFor(
    repeat: repeat,
    date: date ?? now,
    hour: hour,
    minute: 0,
    weekday: weekday,
    now: now,
  );

  test('a one-time reminder keeps the picked date and time', () {
    expect(
      at(ReminderRepeat.none, date: DateTime(2027, 1, 3), hour: 8),
      DateTime(2027, 1, 3, 8),
    );
  });

  test('a daily reminder starts today, or tomorrow if the time has gone', () {
    expect(at(ReminderRepeat.daily), DateTime(2026, 12, 25, 11));
    expect(at(ReminderRepeat.daily, hour: 9), DateTime(2026, 12, 26, 9));
  });

  test('a weekly reminder starts on the next picked weekday', () {
    expect(at(ReminderRepeat.weekly), DateTime(2026, 12, 25, 11));
    expect(at(ReminderRepeat.weekly, hour: 9), DateTime(2027, 1, 1, 9));
    expect(
      at(ReminderRepeat.weekly, weekday: DateTime.monday),
      DateTime(2026, 12, 28, 11),
    );
  });

  group('saving', () {
    late Database db;
    late ReminderList reminders;
    var saves = 0;

    setUp(() async {
      db = await openTestDb();
      saves = 0;
      reminders = ReminderList(ReminderRepository(db))..onSaved = () => saves++;
      await reminders.load();
    });
    tearDown(() => db.close());

    test('add, update and delete are saved and reported', () async {
      await reminders.add(
        title: ' Call ',
        remindAt: now,
        repeat: ReminderRepeat.none,
      );
      final id = reminders.reminders!.single.id;
      expect(reminders.reminders!.single.title, 'Call');

      await reminders.update(
        id,
        title: 'Call home',
        remindAt: now,
        repeat: ReminderRepeat.daily,
      );
      expect(reminders.reminders!.single.repeat, ReminderRepeat.daily);

      await reminders.delete(id);
      expect(reminders.reminders, isEmpty);
      expect(saves, 3);
    });

    test('loading is not reported as a change', () async {
      await reminders.load();

      expect(saves, 0);
    });
  });
}
