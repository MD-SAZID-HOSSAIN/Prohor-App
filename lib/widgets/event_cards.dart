import 'package:material_ui/material_ui.dart';

import '../data/event_rules.dart';
import '../data/models.dart';
import '../data/money.dart';
import '../screens/event_screen.dart' show eventDates;
import '../theme.dart';
import 'budget_bar.dart';
import 'common.dart';

/// The night sky behind an event that is happening.
const eventColors = [Color(0xFF1B2350), Color(0xFF3A4592)];

const _soft = TextStyle(color: Color(0xD9FFFFFF), fontSize: 13);

/// Which day it is of an event of several days, or nothing to add.
String _dayOf(ExpenseEvent event, DateTime today) {
  if (eventStatus(event, today) != EventStatus.running) return '';
  final (:day, :of) = eventDay(event, today);
  return of == 1 ? '' : '  ·  Day $day of $of';
}

/// The dates, and the day it is while the event runs.
String eventWhen(ExpenseEvent event, DateTime today) =>
    '${eventDates(event)}${_dayOf(event, today)}';

/// What can be spent a day for the rest of a running event, today included.
/// Null without a budget, on its last day, or once nothing is left.
({int paisa, int days})? eventAllowance(
  ExpenseEvent event,
  int spent,
  DateTime today,
) {
  final budget = event.budgetPaisa;
  if (budget == null || eventStatus(event, today) != EventStatus.running) {
    return null;
  }
  final (:day, :of) = eventDay(event, today);
  final days = of - day + 1;
  if (days < 2 || spent >= budget) return null;
  return (paisa: (budget - spent) ~/ days ~/ 100 * 100, days: days);
}

/// An event that is happening now, standing out from the rest.
class RunningEventCard extends StatelessWidget {
  const RunningEventCard({
    super.key,
    required this.event,
    required this.spent,
    required this.today,
    required this.onTap,
  });

  final ExpenseEvent event;
  final int spent;
  final DateTime today;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final budget = event.budgetPaisa;
    final allowance = eventAllowance(event, spent, today);

    return GradientCard(
      colors: eventColors,
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  event.name,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  event.countsInMonth ? 'In the month' : 'Not in the month',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          Text(eventWhen(event, today), style: _soft),
          const SizedBox(height: 10),
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.end,
            spacing: 8,
            children: [
              Text(
                formatTaka(spent),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 28,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: 5),
                child: Text(
                  budget == null ? 'spent' : 'of ${formatTaka(budget)}',
                  style: _soft,
                ),
              ),
            ],
          ),
          if (budget != null) ...[
            const SizedBox(height: 8),
            BudgetBar(spent: spent, budget: budget),
            const SizedBox(height: 8),
            Text(
              allowance == null
                  ? leftOrOver(spent, budget)
                  : '${leftOrOver(spent, budget)}  ·  about '
                        '${formatTaka(allowance.paisa)} a day',
              style: const TextStyle(
                color: AppColors.marigold,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// An event to come or gone by, with its date as a calendar leaf.
class EventRow extends StatelessWidget {
  const EventRow({
    super.key,
    required this.event,
    required this.spent,
    required this.today,
    required this.onTap,
  });

  final ExpenseEvent event;
  final int spent;
  final DateTime today;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final quiet = TextStyle(fontSize: 13, color: colors.onSurfaceVariant);
    final coming = eventStatus(event, today) == EventStatus.comingUp;
    final budget = event.budgetPaisa;
    final away = daysBetween(today, event.start);
    final first = !coming
        ? eventDates(event)
        : '${eventDates(event)}  ·  '
              '${away == 1 ? 'tomorrow' : 'in $away days'}';
    final second = coming
        ? (budget == null ? '' : 'Budget ${formatTaka(budget)}')
        : [
            if (budget != null && spent > budget) leftOrOver(spent, budget),
            if (!event.countsInMonth) 'Not in the month',
          ].join('  ·  ');

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 4),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              DateBlock(date: event.start),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      event.name,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(first, style: quiet),
                    if (second.isNotEmpty)
                      Text(second, style: quiet.copyWith(fontSize: 12)),
                  ],
                ),
              ),
              if (!coming || spent > 0) ...[
                const SizedBox(width: 8),
                Text(
                  formatTaka(spent),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
