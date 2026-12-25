import 'package:intl/intl.dart';

/// How a task was planned. The name is stored in todos.period.
enum DuePeriod { day, week, month }

/// Where a task is listed, in this order.
enum TaskSection {
  overdue,
  today,
  tomorrow,
  thisWeek,
  thisMonth,
  later,
  noDate,
}

/// The Friday that ends [day]'s week. The week runs Saturday to Friday.
DateTime weekEnd(DateTime day) => DateTime(
  day.year,
  day.month,
  day.day + (DateTime.friday - day.weekday) % 7,
);

/// Decided only by the due date and today's date. [due] and [today] are dates.
TaskSection sectionFor(DateTime? due, DateTime today) {
  if (due == null) return TaskSection.noDate;
  if (due.isBefore(today)) return TaskSection.overdue;
  if (due == today) return TaskSection.today;
  if (due == DateTime(today.year, today.month, today.day + 1)) {
    return TaskSection.tomorrow;
  }
  if (!due.isAfter(weekEnd(today))) return TaskSection.thisWeek;
  final monthEnd = DateTime(today.year, today.month + 1, 0);
  return due.isAfter(monthEnd) ? TaskSection.later : TaskSection.thisMonth;
}

/// The day a task is due by, and what the user chose to get it.
class Due {
  Due(this.period, DateTime date)
    : date = DateTime(date.year, date.month, date.day);

  Due.today(DateTime today) : this(DuePeriod.day, today);

  Due.tomorrow(DateTime today)
    : this(DuePeriod.day, DateTime(today.year, today.month, today.day + 1));

  Due.thisWeek(DateTime today) : this(DuePeriod.week, weekEnd(today));

  /// The last day of [month]'s month.
  Due.month(DateTime month)
    : this(DuePeriod.month, DateTime(month.year, month.month + 1, 0));

  final DuePeriod period;
  final DateTime date;

  /// For example 'Fri 8 Jan' or 'March 2027'.
  String label(DateTime today) {
    if (period == DuePeriod.month) return DateFormat('MMMM y').format(date);
    final pattern = date.year == today.year ? 'EEE d MMM' : 'EEE d MMM y';
    return DateFormat(pattern).format(date);
  }

  /// For example 'Due Fri 8 Jan'.
  String describe(DateTime today) => 'Due ${label(today)}';

  @override
  bool operator ==(Object other) =>
      other is Due && other.period == period && other.date == date;

  @override
  int get hashCode => Object.hash(period, date);
}
