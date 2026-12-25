import 'dart:math';

import '../data/dates.dart';
import '../data/due.dart';
import '../data/models.dart';
import '../data/settings.dart';
import 'prayer_times.dart';

/// How today is going: tasks still to do (due today or overdue), tasks
/// finished today, and how many of the first are overdue.
({int left, int done, int overdue}) taskProgress(
  List<Todo> todos,
  DateTime today,
) {
  var left = 0, done = 0, overdue = 0;
  for (final todo in todos) {
    if (todo.completed) {
      if (dateKey(todo.completedAt!) == dateKey(today)) done++;
      continue;
    }
    switch (sectionFor(todo.due?.date, today)) {
      case TaskSection.overdue:
        overdue++;
        left++;
      case TaskSection.today:
        left++;
      default:
        break;
    }
  }
  return (left: left, done: done, overdue: overdue);
}

/// When [reminder] rings on [day], or null if it does not ring that day. A
/// repeating one does not ring before the time it was set to start.
DateTime? occurrenceOn(Reminder reminder, DateTime day) {
  final start = reminder.remindAt;
  final at = DateTime(day.year, day.month, day.day, start.hour, start.minute);
  switch (reminder.repeat) {
    case ReminderRepeat.none:
      return dateKey(start) == dateKey(day) ? start : null;
    case ReminderRepeat.daily:
      return at.isBefore(start) ? null : at;
    case ReminderRepeat.weekly:
      return at.weekday != start.weekday || at.isBefore(start) ? null : at;
  }
}

/// The time from [now] until [at], in a few words.
String untilText(DateTime now, DateTime at) {
  final minutes = (at.difference(now).inSeconds / 60).ceil();
  if (minutes < 60) return 'in ${max(1, minutes)}m';
  if (minutes < 24 * 60) {
    final rest = minutes % 60;
    return rest == 0 ? 'in ${minutes ~/ 60}h' : 'in ${minutes ~/ 60}h ${rest}m';
  }
  // Counted in UTC, so that a clock change does not lose a day.
  final days = DateTime.utc(
    at.year,
    at.month,
    at.day,
  ).difference(DateTime.utc(now.year, now.month, now.day)).inDays;
  return days == 1 ? 'tomorrow' : 'in $days days';
}

/// How long after a prayer starts its quick time is.
const _afterPrayer = Duration(minutes: 10);

/// Times that can be chosen with one tap, each the next of its kind after
/// [now], a phone-local time. A prayer's time is fixed when chosen: a
/// repeating reminder does not move as the prayer does.
List<({String label, DateTime at})> quickTimes(
  DateTime now,
  AppSettings settings,
) {
  DateTime after(PrayerSlot slot) {
    late DateTime at;
    for (var i = 0; i < 3; i++) {
      final day = DateTime(now.year, now.month, now.day + i);
      final prayer = computeDayTimes(day, settings).of(slot);
      at = DateTime.fromMillisecondsSinceEpoch(prayer.millisecondsSinceEpoch)
          .add(_afterPrayer);
      if (at.isAfter(now)) break;
    }
    return at;
  }

  final tonight = DateTime(now.year, now.month, now.day, 20);
  return [
    (
      label: 'In 1 hour',
      at: DateTime(now.year, now.month, now.day, now.hour + 1, now.minute),
    ),
    (label: 'After Asr', at: after(PrayerSlot.asr)),
    (label: 'After Maghrib', at: after(PrayerSlot.maghrib)),
    if (tonight.isAfter(now)) (label: 'Tonight', at: tonight),
    (label: 'Tomorrow', at: DateTime(now.year, now.month, now.day + 1, 9)),
  ];
}
