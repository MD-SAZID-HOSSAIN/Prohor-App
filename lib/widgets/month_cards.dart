import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../data/dates.dart';
import '../data/expense_summary.dart';
import '../data/money.dart';
import '../theme.dart';
import 'budget_bar.dart';
import 'common.dart';

/// White that steps back, for the lesser words on a coloured card.
const _soft = Color(0xD9FFFFFF);

/// The month at a glance: what was spent, what is left and how much that is a
/// day.
class MonthCard extends StatelessWidget {
  const MonthCard({
    super.key,
    required this.month,
    required this.spent,
    required this.budget,
    required this.apart,
    required this.today,
    required this.onPrevious,
    required this.onNext,
    required this.onBudget,
    required this.onEvents,
  });

  final DateTime month;
  final int spent;
  final int? budget;

  /// Spent in events that are not added to the month.
  final int apart;

  /// Set only for the current month, which has days left.
  final DateTime? today;
  final VoidCallback onPrevious;
  final VoidCallback? onNext;
  final VoidCallback onBudget;
  final VoidCallback onEvents;

  @override
  Widget build(BuildContext context) {
    final budget = this.budget;
    final today = this.today;
    final allowance = budget == null || today == null
        ? null
        : dailyAllowance(budget - spent, today);
    const white = TextStyle(color: Colors.white);
    const soft = TextStyle(color: _soft, fontSize: 13);

    Widget arrow(String tip, IconData icon, VoidCallback? onPressed) =>
        IconButton(
          tooltip: tip,
          icon: Icon(icon),
          color: Colors.white,
          disabledColor: Colors.white38,
          visualDensity: VisualDensity.compact,
          onPressed: onPressed,
        );

    return GradientCard(
      key: const Key('month-card'),
      colors: const [Color(0xFF0E5C4A), Color(0xFF17667A)],
      padding: const EdgeInsets.fromLTRB(16, 2, 16, 12),
      onTap: onBudget,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              arrow('Previous month', Icons.chevron_left, onPrevious),
              Expanded(
                child: Text(
                  DateFormat('MMMM y').format(month),
                  textAlign: TextAlign.center,
                  style: white.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
              arrow('Next month', Icons.chevron_right, onNext),
            ],
          ),
          Row(
            children: [
              Expanded(
                child: Wrap(
                  crossAxisAlignment: WrapCrossAlignment.end,
                  spacing: 8,
                  children: [
                    Text(
                      formatTaka(spent),
                      style: white.copyWith(
                        fontSize: 32,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Text(
                        budget == null ? 'spent' : 'of ${formatTaka(budget)}',
                        style: soft,
                      ),
                    ),
                  ],
                ),
              ),
              if (budget != null)
                const Icon(Icons.edit_outlined, size: 18, color: _soft),
            ],
          ),
          const SizedBox(height: 6),
          if (budget == null)
            const Row(
              children: [
                Icon(Icons.add, size: 18, color: AppColors.marigold),
                SizedBox(width: 4),
                Flexible(
                  child: Text(
                    'Set a monthly budget',
                    style: TextStyle(
                      color: AppColors.marigold,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            )
          else ...[
            BudgetBar(spent: spent, budget: budget),
            const SizedBox(height: 7),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              children: [
                Text(
                  leftOrOver(spent, budget),
                  style: white.copyWith(fontWeight: FontWeight.w700),
                ),
                if (allowance != null)
                  Text(
                    allowance.days == 1
                        ? '${formatTaka(allowance.paisa)} for today'
                        : '${formatTaka(allowance.paisa)} a day for '
                              '${allowance.days} days',
                    style: soft,
                  ),
              ],
            ),
          ],
          if (apart > 0) ...[
            const Divider(color: Colors.white24, height: 14),
            InkWell(
              onTap: onEvents,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Plus ${formatTaka(apart)} in events',
                        style: white.copyWith(fontWeight: FontWeight.w600),
                      ),
                    ),
                    const Icon(Icons.chevron_right, size: 18, color: _soft),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// A bar for each of the last seven days. A tap opens that day.
class WeekCard extends StatelessWidget {
  const WeekCard({super.key, required this.week, required this.onDay});

  /// Oldest first; the last is today.
  final List<(DateTime, int)> week;
  final void Function(DateTime day) onDay;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final total = week.fold(0, (sum, day) => sum + day.$2);
    final most = week.fold(1, (most, day) => day.$2 > most ? day.$2 : most);
    final quiet = TextStyle(fontSize: 11, color: colors.onSurfaceVariant);

    return Card(
      key: const Key('week'),
      margin: const EdgeInsets.symmetric(vertical: 4),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Last 7 days',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                  ),
                ),
                Text(
                  '${formatTaka((total / week.length / 100).round() * 100)} '
                  'a day',
                  style: quiet.copyWith(fontSize: 12),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (final (day, spent) in week)
                  Expanded(
                    child: InkWell(
                      key: Key('bar-${dateKey(day)}'),
                      onTap: () => onDay(day),
                      borderRadius: BorderRadius.circular(8),
                      child: Column(
                        children: [
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              spent == 0
                                  ? ''
                                  : NumberFormat(
                                      '#,##,##0',
                                      'en_IN',
                                    ).format((spent / 100).round()),
                              style: quiet.copyWith(
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Container(
                            width: 22,
                            height: 4 + 30 * spent / most,
                            decoration: BoxDecoration(
                              color: day == week.last.$1
                                  ? AppColors.marigold
                                  : colors.primaryContainer,
                              borderRadius: BorderRadius.circular(5),
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            day == week.last.$1
                                ? 'Today'
                                : DateFormat('EEE').format(day),
                            maxLines: 1,
                            softWrap: false,
                            style: day == week.last.$1
                                ? const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                  )
                                : quiet,
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
