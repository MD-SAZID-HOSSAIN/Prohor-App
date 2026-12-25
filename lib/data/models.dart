import 'due.dart';
import 'money.dart' as money;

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
    this.due,
    this.note,
  });

  factory Todo.fromRow(Map<String, Object?> row) {
    final completedAt = row['completed_at'] as String?;
    final period = row['period'] as String?;
    final dueDate = row['due_date'] as String?;
    return Todo(
      id: row['id'] as int,
      title: row['title'] as String,
      completed: row['completed'] == 1,
      createdAt: DateTime.parse(row['created_at'] as String),
      completedAt: completedAt == null ? null : DateTime.parse(completedAt),
      due: period == null || dueDate == null
          ? null
          : Due(DuePeriod.values.byName(period), DateTime.parse(dueDate)),
      note: row['note'] as String?,
    );
  }

  final int id;
  final String title;
  final bool completed;
  final DateTime createdAt;
  final DateTime? completedAt;

  /// Null for a task without a date.
  final Due? due;

  /// A longer description, if one was written.
  final String? note;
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

/// The names are the values stored in expenses.category.
enum ExpenseCategory {
  food,
  transport,
  bills,
  shopping,
  health,
  education,
  family,
  charity,
  other;

  String get label => '${name[0].toUpperCase()}${name.substring(1)}';
}

/// What the user enters for an expense.
typedef ExpenseDetails = ({
  String item,
  ExpenseCategory category,
  int pricePaisa,
  int quantityHundredths,
  DateTime spentOn,
  int? eventId,
});

class Expense {
  const Expense({
    required this.id,
    required this.item,
    required this.category,
    required this.pricePaisa,
    required this.quantityHundredths,
    required this.spentOn,
    required this.createdAt,
    this.eventId,
  });

  factory Expense.fromRow(Map<String, Object?> row) => Expense(
    id: row['id'] as int,
    item: row['item'] as String,
    category: ExpenseCategory.values.byName(row['category'] as String),
    pricePaisa: row['price_paisa'] as int,
    quantityHundredths: row['quantity_hundredths'] as int,
    spentOn: DateTime.parse(row['spent_on'] as String),
    createdAt: DateTime.parse(row['created_at'] as String),
    eventId: row['event_id'] as int?,
  );

  final int id;

  /// May be empty.
  final String item;
  final ExpenseCategory category;
  final int pricePaisa;

  /// 100 is one; 50 is a half.
  final int quantityHundredths;
  final DateTime spentOn;
  final DateTime createdAt;

  /// The event it belongs to, if any.
  final int? eventId;

  int get totalPaisa => money.totalPaisa(pricePaisa, quantityHundredths);

  /// What to call it in a list.
  String get title => item.isEmpty ? category.label : item;
}

/// What the user enters for an event. A single day starts and ends on it.
typedef EventDetails = ({
  String name,
  DateTime start,
  DateTime end,
  int? budgetPaisa,
  bool countsInMonth,
});

/// An occasion whose spending is followed: a trip, a wedding, one day.
/// (Not called `Event`, which is too easily mistaken for other things.)
class ExpenseEvent {
  const ExpenseEvent({
    required this.id,
    required this.name,
    required this.start,
    required this.end,
    required this.budgetPaisa,
    required this.countsInMonth,
    required this.createdAt,
  });

  factory ExpenseEvent.fromRow(Map<String, Object?> row) => ExpenseEvent(
    id: row['id'] as int,
    name: row['name'] as String,
    start: DateTime.parse(row['start_date'] as String),
    end: DateTime.parse(row['end_date'] as String),
    budgetPaisa: row['budget_paisa'] as int?,
    countsInMonth: row['counts_in_month'] == 1,
    createdAt: DateTime.parse(row['created_at'] as String),
  );

  final int id;
  final String name;
  final DateTime start;

  /// The last day, included.
  final DateTime end;

  /// Null for no budget.
  final int? budgetPaisa;

  /// Whether its expenses use up the monthly budget.
  final bool countsInMonth;
  final DateTime createdAt;

  bool covers(DateTime day) => !day.isBefore(start) && !day.isAfter(end);
}
