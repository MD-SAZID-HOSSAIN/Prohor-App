import 'package:flutter_test/flutter_test.dart';
import 'package:prayer_app/data/due.dart';
import 'package:prayer_app/data/models.dart';
import 'package:prayer_app/services/overview.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;

import 'next_prayer_test.dart' show dhaka;

Todo todo(int id, {Due? due, DateTime? doneAt}) => Todo(
  id: id,
  title: 't$id',
  completed: doneAt != null,
  createdAt: DateTime(2026, 12, 20),
  completedAt: doneAt,
  due: due,
);

Reminder reminder(DateTime at, [ReminderRepeat repeat = ReminderRepeat.none]) =>
    Reminder(
      id: 1,
      title: 'r',
      remindAt: at,
      repeat: repeat,
      notificationId: 1000000001,
    );

void main() {
  setUpAll(tz_data.initializeTimeZones);

  // Saturday 26 December 2026.
  final today = DateTime(2026, 12, 26);

  test('today counts overdue and today as left, and what was finished', () {
    final progress = taskProgress([
      todo(1, due: Due.today(DateTime(2026, 12, 20))),
      todo(2, due: Due.today(today)),
      todo(3, due: Due.tomorrow(today)),
      todo(4),
      todo(5, doneAt: DateTime(2026, 12, 26, 9)),
      todo(6, doneAt: DateTime(2026, 12, 25, 9)),
    ], today);

    expect(progress, (left: 2, done: 1, overdue: 1));
  });

  test('when a reminder rings on a given day', () {
    final at = DateTime(2026, 12, 20, 7, 30);
    expect(occurrenceOn(reminder(at), today), isNull);
    expect(
      occurrenceOn(reminder(DateTime(2026, 12, 26, 17)), today),
      DateTime(2026, 12, 26, 17),
    );
    expect(
      occurrenceOn(reminder(at, ReminderRepeat.daily), today),
      DateTime(2026, 12, 26, 7, 30),
    );
    // A daily one that starts tomorrow has not begun.
    expect(
      occurrenceOn(
        reminder(DateTime(2026, 12, 27, 7), ReminderRepeat.daily),
        today,
      ),
      isNull,
    );
    // 19 December 2026 is a Saturday, like the 26th.
    expect(
      occurrenceOn(
        reminder(DateTime(2026, 12, 19, 9), ReminderRepeat.weekly),
        today,
      ),
      DateTime(2026, 12, 26, 9),
    );
    expect(
      occurrenceOn(
        reminder(DateTime(2026, 12, 18, 9), ReminderRepeat.weekly),
        today,
      ),
      isNull,
    );
  });

  test('the time left is short and plain', () {
    final now = DateTime(2026, 12, 26, 14, 48);
    expect(untilText(now, DateTime(2026, 12, 26, 14, 48, 30)), 'in 1m');
    expect(untilText(now, DateTime(2026, 12, 26, 15, 20)), 'in 32m');
    expect(untilText(now, DateTime(2026, 12, 26, 15, 48)), 'in 1h');
    expect(untilText(now, DateTime(2026, 12, 26, 17)), 'in 2h 12m');
    expect(untilText(now, DateTime(2026, 12, 27, 18)), 'tomorrow');
    expect(untilText(now, DateTime(2027, 1, 1, 11)), 'in 6 days');
  });

  test('quick times are the next of each', () {
    final afternoon = quickTimes(DateTime(2026, 12, 26, 14, 48), dhaka);

    expect(
      [for (final q in afternoon) (q.label, q.at)],
      [
        ('In 1 hour', DateTime(2026, 12, 26, 15, 48)),
        ('After Asr', DateTime(2026, 12, 26, 15, 53)),
        ('After Maghrib', DateTime(2026, 12, 26, 17, 32)),
        ('Tonight', DateTime(2026, 12, 26, 20)),
        ('Tomorrow', DateTime(2026, 12, 27, 9)),
      ],
    );

    final night = quickTimes(DateTime(2026, 12, 26, 21), dhaka);
    expect(
      [for (final q in night) q.label],
      ['In 1 hour', 'After Asr', 'After Maghrib', 'Tomorrow'],
    );
    expect(night[1].at.day, 27);
  });
}
