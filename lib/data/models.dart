/// Columns of prayer_log. The names are the column names.
/// (Not called `Prayer`, which adhan_dart already uses.)
enum PrayerSlot { fajr, dhuhr, asr, maghrib, isha, witr }

/// Stored as 1 or 2. "Not marked" is NULL, so it has no value here.
enum PrayerStatus {
  prayed(1),
  missed(2);

  const PrayerStatus(this.code);
  final int code;

  static PrayerStatus? fromCode(int? code) => switch (code) {
    1 => prayed,
    2 => missed,
    _ => null,
  };
}

class Todo {
  const Todo({
    required this.id,
    required this.title,
    required this.completed,
    required this.createdAt,
    this.completedAt,
  });

  factory Todo.fromRow(Map<String, Object?> row) {
    final completedAt = row['completed_at'] as String?;
    return Todo(
      id: row['id'] as int,
      title: row['title'] as String,
      completed: row['completed'] == 1,
      createdAt: DateTime.parse(row['created_at'] as String),
      completedAt: completedAt == null ? null : DateTime.parse(completedAt),
    );
  }

  final int id;
  final String title;
  final bool completed;
  final DateTime createdAt;
  final DateTime? completedAt;
}

/// The names are the values stored in reminders.repeat.
enum ReminderRepeat { none, daily, weekly }

class Reminder {
  const Reminder({
    required this.id,
    required this.title,
    required this.remindAt,
    required this.repeat,
    required this.notificationId,
  });

  factory Reminder.fromRow(Map<String, Object?> row) => Reminder(
    id: row['id'] as int,
    title: row['title'] as String,
    remindAt: DateTime.parse(row['remind_at'] as String),
    repeat: ReminderRepeat.values.byName(row['repeat'] as String),
    notificationId: row['notification_id'] as int,
  );

  final int id;
  final String title;
  final DateTime remindAt;
  final ReminderRepeat repeat;
  final int notificationId;
}
