import 'dart:async';

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../data/event_rules.dart';
import '../data/expense_summary.dart';
import '../data/models.dart';
import '../data/money.dart';
import '../expense_list.dart';
import '../widgets/common.dart';
import '../widgets/expense_lists.dart';
import 'expense_editor.dart';

/// What was spent on one date.
class DayScreen extends StatelessWidget {
  const DayScreen({super.key, required this.day});

  final DateTime day;

  @override
  Widget build(BuildContext context) {
    final list = context.watch<ExpenseList>();
    final all = list.expenses ?? const <Expense>[];
    // As on the month: what is not in it is listed and totalled apart.
    final entries = splitByBudget(
      all.where((e) => e.spentOn == day).toList(),
      list.events,
    );

    Widget card(List<Expense> shown) => Card(
      child: Column(children: [for (final e in shown) ExpenseTile(expense: e)]),
    );

    return Scaffold(
      appBar: AppBar(title: Text(DateFormat('EEE d MMM').format(day))),
      body: WithButton(
        buttonKey: const Key('add-expense'),
        label: 'Add expense',
        onPressed: () => unawaited(openExpenseEditor(context, date: day)),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
              child: Text(
                'Spent ${formatTaka(sumOf(entries.counted))}',
                style: Theme.of(context).textTheme.headlineSmall
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
            if (entries.counted.isNotEmpty) card(entries.counted),
            if (entries.counted.isEmpty && entries.apart.isEmpty)
              const Padding(
                padding: EdgeInsets.all(4),
                child: Text('Nothing spent on this day.'),
              ),
            if (entries.apart.isNotEmpty) ...[
              Padding(
                key: const Key('day-apart'),
                padding: const EdgeInsets.fromLTRB(4, 14, 4, 0),
                child: Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Not in the month',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    Text(
                      formatTaka(sumOf(entries.apart)),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
              ),
              card(entries.apart),
            ],
          ],
        ),
      ),
    );
  }
}
