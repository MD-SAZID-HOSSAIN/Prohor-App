import 'package:intl/intl.dart';
import 'package:timezone/timezone.dart' as tz;

import '../data/models.dart';
import '../data/settings.dart';
import 'prayer_times.dart';

/// How far ahead adhan is scheduled. 30 days x 5 prayers = 150 alarms.
const scheduleDays = 30;

/// Clear of the adhan IDs (YYYYMMDD * 10 + n) and reminder IDs (1000000000+).
const testNotificationId = 1;

/// Alarms end after [scheduleDays] unless the app is opened again, so it asks
/// to be opened: this many days before the last one, and on that day.
const _renewNotices = {2: 3, 3: 0};

/// Decides the channel, and so the sound.
enum NotificationKind { adhan, silentPrayer, reminder, renew }

/// One notification to hand to the phone.
class PlannedNotification {
  const PlannedNotification({
    required this.id,
    required this.at,
    required this.kind,
    required this.title,
    this.body,
    this.repeat = ReminderRepeat.none,
  });

  final int id;
  final tz.TZDateTime at;
  final NotificationKind kind;
  final String title;
  final String? body;
  final ReminderRepeat repeat;
}

/// Everything that should be pending right now. It is rebuilt from the
/// settings and the database each time, so nothing else has to be remembered.
/// Reminders are wall-clock times in [tz.local], the phone's zone.
List<PlannedNotification> planNotifications({
  required AppSettings settings,
  required List<Reminder> reminders,
  required DateTime now,
  DateTime? testAt,
}) {
  final zone = tz.getLocation(settings.timeZone);
  final today = tz.TZDateTime.from(now, zone);
  final kind = settings.adhanEnabled
      ? NotificationKind.adhan
      : NotificationKind.silentPrayer;
  final planned = <PlannedNotification>[];

  for (var i = 0; i < scheduleDays; i++) {
    final day = DateTime(today.year, today.month, today.day + i);
    final times = computeDayTimes(day, settings);
    final dayId = day.year * 10000 + day.month * 100 + day.day;
    final prayers = [
      times.fajr,
      times.dhuhr,
      times.asr,
      times.maghrib,
      times.isha,
    ];
    for (var n = 0; n < prayers.length; n++) {
      if (!prayers[n].isAfter(now)) continue;
      planned.add(
        PlannedNotification(
          id: dayId * 10 + n,
          at: prayers[n],
          kind: kind,
          title: 'Adhan: ${prayerName(adjustableSlots[n])}',
          body: DateFormat('h:mm a').format(prayers[n]),
        ),
      );
    }
  }

  for (final reminder in reminders) {
    final at = nextOccurrence(reminder, now);
    if (at == null) continue;
    planned.add(
      PlannedNotification(
        id: reminder.notificationId,
        at: at,
        kind: NotificationKind.reminder,
        title: reminder.title,
        repeat: reminder.repeat,
      ),
    );
  }

  final last = DateTime(today.year, today.month, today.day + scheduleDays - 1);
  final what = settings.adhanEnabled ? 'the adhan' : 'prayer messages';
  for (final MapEntry(key: id, value: before) in _renewNotices.entries) {
    planned.add(
      PlannedNotification(
        id: id,
        at: tz.TZDateTime(zone, last.year, last.month, last.day - before, 10),
        kind: NotificationKind.renew,
        title: 'Open Prohor to keep $what on',
        body:
            'Prayer times are set up to ${DateFormat('d MMMM').format(last)}.',
      ),
    );
  }

  if (testAt != null && testAt.isAfter(now)) {
    planned.add(
      PlannedNotification(
        id: testNotificationId,
        at: tz.TZDateTime.from(testAt, zone),
        kind: kind,
        title: 'Adhan: test',
      ),
    );
  }

  return planned..sort((a, b) => a.at.compareTo(b.at));
}

/// When [reminder] rings next, or null for a one-time reminder that has passed.
/// The screens show this same time.
tz.TZDateTime? nextOccurrence(Reminder reminder, DateTime now) {
  var at = tz.TZDateTime.from(reminder.remindAt, tz.local);
  final stepDays = switch (reminder.repeat) {
    ReminderRepeat.none => 0,
    ReminderRepeat.daily => 1,
    ReminderRepeat.weekly => 7,
  };
  if (stepDays == 0) return at.isAfter(now) ? at : null;
  // Stepping the calendar day keeps the wall-clock time across clock changes.
  while (!at.isAfter(now)) {
    at = tz.TZDateTime(
      tz.local,
      at.year,
      at.month,
      at.day + stepDays,
      at.hour,
      at.minute,
    );
  }
  return at;
}
