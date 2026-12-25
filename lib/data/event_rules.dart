import 'expense_summary.dart';
import 'models.dart';

enum EventStatus { running, comingUp, past }

EventStatus eventStatus(ExpenseEvent event, DateTime today) {
  if (event.start.isAfter(today)) return EventStatus.comingUp;
  return event.end.isBefore(today) ? EventStatus.past : EventStatus.running;
}

/// How long a finished event is still offered when adding an expense.
const _recentlyEnded = 7;

/// The events to choose from when adding an expense dated [date].
List<ExpenseEvent> offeredEvents(
  List<ExpenseEvent> events,
  DateTime today,
  DateTime date,
) {
  final since = DateTime(today.year, today.month, today.day - _recentlyEnded);
  return [
    for (final e in events)
      if (!e.end.isBefore(since) || e.covers(date)) e,
  ];
}

/// The event an expense dated [date] goes into unless the user says otherwise:
/// the one covering it that started last.
ExpenseEvent? defaultEvent(List<ExpenseEvent> events, DateTime date) {
  ExpenseEvent? best;
  for (final e in events) {
    if (!e.covers(date)) continue;
    if (best == null ||
        e.start.isAfter(best.start) ||
        (e.start == best.start && e.createdAt.isAfter(best.createdAt))) {
      best = e;
    }
  }
  return best;
}

/// Separates what uses up the monthly budget from what is in events that do
/// not.
({List<Expense> counted, List<Expense> apart}) splitByBudget(
  List<Expense> expenses,
  List<ExpenseEvent> events,
) {
  final outside = {
    for (final e in events)
      if (!e.countsInMonth) e.id,
  };
  return (
    counted: [
      for (final e in expenses)
        if (!outside.contains(e.eventId)) e,
    ],
    apart: [
      for (final e in expenses)
        if (outside.contains(e.eventId)) e,
    ],
  );
}

/// Calendar days from [from] to [to]; a clock change does not count.
int daysBetween(DateTime from, DateTime to) => DateTime.utc(
  to.year,
  to.month,
  to.day,
).difference(DateTime.utc(from.year, from.month, from.day)).inDays;

/// Which day of the event [today] is, counting from 1, and how long it lasts.
({int day, int of}) eventDay(ExpenseEvent event, DateTime today) => (
  day: daysBetween(event.start, today) + 1,
  of: daysBetween(event.start, event.end) + 1,
);

/// What a cost of [cost] would leave: of its event's budget if it has one,
/// else of the month's. Null when neither applies. [replacing] is the expense
/// being changed, so that it is not counted twice.
({String? event, int left})? leftAfter({
  required List<Expense> expenses,
  required List<ExpenseEvent> events,
  required int? monthBudget,
  required DateTime date,
  required int? eventId,
  required int cost,
  int? replacing,
}) {
  final others = [
    for (final e in expenses)
      if (e.id != replacing) e,
  ];
  final event = events.where((e) => e.id == eventId).firstOrNull;
  final eventBudget = event?.budgetPaisa;
  if (event != null && eventBudget != null) {
    final spent = sumOf(others.where((e) => e.eventId == event.id));
    return (event: event.name, left: eventBudget - spent - cost);
  }
  if (monthBudget == null || (event != null && !event.countsInMonth)) {
    return null;
  }
  final counted = splitByBudget(others, events).counted;
  final spent = summarizeMonth(counted, date).total;
  return (event: null, left: monthBudget - spent - cost);
}
