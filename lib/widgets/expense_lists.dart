import 'dart:async';

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../data/dates.dart';
import '../data/expense_summary.dart';
import '../data/models.dart';
import '../data/money.dart';
import '../screens/expense_editor.dart';
import 'category_style.dart';
import 'expense_sheets.dart';

/// Where the money went, in a row of chips: the full breakdown first, then
/// each category, largest first. A tap on one shows only that one.
class CategoryChips extends StatelessWidget {
  const CategoryChips({
    super.key,
    required this.byCategory,
    required this.selected,
    required this.onSelect,
    required this.when,
  });

  /// Largest first.
  final List<(ExpenseCategory, int)> byCategory;
  final ExpenseCategory? selected;

  /// Null shows everything again.
  final void Function(ExpenseCategory? category) onSelect;

  /// What the breakdown is of: a month or an event.
  final String when;

  Future<void> _breakdown(BuildContext context) async {
    final chosen = await showSheet<ExpenseCategory>(
      context,
      BreakdownSheet(byCategory: byCategory, when: when),
    );
    if (chosen != null) onSelect(chosen);
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: 48,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              ActionChip(
                key: const Key('breakdown'),
                avatar: Icon(Icons.pie_chart_outline, color: colors.primary),
                label: const Text('Breakdown'),
                shape: const StadiumBorder(),
                onPressed: () => unawaited(_breakdown(context)),
              ),
              for (final (category, amount) in byCategory)
                Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: ChoiceChip(
                    key: Key('chip-${category.name}'),
                    avatar: CategoryAvatar(category: category, radius: 12),
                    label: Text('${category.label} ${formatTaka(amount)}'),
                    showCheckmark: false,
                    selected: category == selected,
                    selectedColor: colors.primaryContainer,
                    labelStyle: TextStyle(
                      color: category == selected
                          ? colors.onPrimaryContainer
                          : colors.onSurface,
                    ),
                    shape: const StadiumBorder(),
                    onSelected: (on) => onSelect(on ? category : null),
                  ),
                ),
            ],
          ),
        ),
        if (selected != null)
          Padding(
            padding: const EdgeInsets.all(4),
            child: Text(
              'Showing ${selected!.label} only. Tap it again to show all.',
              style: TextStyle(color: colors.onSurfaceVariant),
            ),
          ),
      ],
    );
  }
}

/// Every category with its amount and share. A tap returns that category.
class BreakdownSheet extends StatelessWidget {
  const BreakdownSheet({
    super.key,
    required this.byCategory,
    required this.when,
  });

  /// Largest first.
  final List<(ExpenseCategory, int)> byCategory;
  final String when;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final quiet = TextStyle(color: theme.colorScheme.onSurfaceVariant);
    final percent = shares(byCategory);
    final total = byCategory.fold(0, (sum, c) => sum + c.$2);
    final largest = byCategory.isEmpty ? 1 : byCategory.first.$2;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Where the money went',
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        Text('$when  ·  ${formatTaka(total)}', style: quiet),
        const SizedBox(height: 8),
        Flexible(
          child: SingleChildScrollView(
            child: Column(
              children: [
                for (final (i, (category, amount)) in byCategory.indexed)
                  InkWell(
                    key: Key('category-${category.name}'),
                    onTap: () => Navigator.pop(context, category),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Row(
                        children: [
                          CategoryAvatar(category: category),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Row(
                                  children: [
                                    Text(
                                      category.label,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        '${percent[i]}%',
                                        style: quiet.copyWith(fontSize: 12),
                                      ),
                                    ),
                                    Text(
                                      formatTaka(amount),
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(4),
                                  child: LinearProgressIndicator(
                                    value: amount / largest,
                                    minHeight: 7,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// One expense in a list. A tap edits it.
class ExpenseTile extends StatelessWidget {
  const ExpenseTile({super.key, required this.expense});

  final Expense expense;

  @override
  Widget build(BuildContext context) => ListTile(
    // Close rows, so that more of them are on screen.
    visualDensity: const VisualDensity(vertical: -2),
    leading: CategoryAvatar(category: expense.category),
    title: Text(
      expense.title,
      style: const TextStyle(fontWeight: FontWeight.w600),
    ),
    subtitle: Text(
      expense.quantityHundredths == 100
          ? expense.category.label
          : '${expense.category.label} · '
                '${formatQuantity(expense.quantityHundredths)} × '
                '${formatTaka(expense.pricePaisa)}',
    ),
    trailing: Text(
      formatTaka(expense.totalPaisa),
      style: TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w700,
        color: Theme.of(context).colorScheme.onSurface,
      ),
    ),
    onTap: () => unawaited(openExpenseEditor(context, existing: expense)),
  );
}

/// A card of entries under a heading for each day with its total.
List<Widget> expensesByDay(
  BuildContext context,
  List<DaySpending> days,
  DateTime today, {
  ExpenseCategory? only,
}) {
  final yesterday = DateTime(today.year, today.month, today.day - 1);
  const style = TextStyle(fontWeight: FontWeight.w700);
  final widgets = <Widget>[];
  for (final day in days) {
    final entries = only == null
        ? day.entries
        : day.entries.where((e) => e.category == only).toList();
    if (entries.isEmpty) continue;
    final label = day.day == today
        ? 'Today'
        : day.day == yesterday
        ? 'Yesterday'
        : DateFormat('EEE d MMM').format(day.day);
    widgets
      ..add(
        Padding(
          key: Key('day-${dateKey(day.day)}'),
          padding: const EdgeInsets.fromLTRB(4, 14, 4, 0),
          child: Row(
            children: [
              Expanded(child: Text(label, style: style)),
              Text(formatTaka(sumOf(entries)), style: style),
            ],
          ),
        ),
      )
      ..add(
        Card(
          child: Column(
            children: [for (final e in entries) ExpenseTile(expense: e)],
          ),
        ),
      );
  }
  return widgets;
}
