import 'dart:async';

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../data/dates.dart';
import '../data/expense_summary.dart';
import '../data/models.dart';
import '../data/money.dart';
import '../expense_list.dart';
import '../widgets/budget_bar.dart';
import '../widgets/common.dart';
import '../widgets/event_cards.dart';
import '../widgets/expense_lists.dart';
import 'event_editor.dart';
import 'expense_editor.dart';

/// For example '5 Jan' or '5 Jan to 8 Jan'.
String eventDates(ExpenseEvent event) {
  final format = DateFormat('d MMM');
  return event.start == event.end
      ? format.format(event.start)
      : '${format.format(event.start)} to ${format.format(event.end)}';
}

Future<void> openEvent(BuildContext context, int id) =>
    Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => EventScreen(id: id)));

/// One event: its total, budget, categories and entries.
class EventScreen extends StatefulWidget {
  const EventScreen({super.key, required this.id});

  final int id;

  @override
  State<EventScreen> createState() => _EventScreenState();
}

class _EventScreenState extends State<EventScreen> {
  /// Set while the entries of one category are shown.
  ExpenseCategory? _only;

  Future<void> _edit(ExpenseEvent event) async {
    final list = context.read<ExpenseList>();
    final navigator = Navigator.of(context);
    final removal = await openEventEditor(context, event);
    if (removal == null) return;
    navigator.pop();
    await list.deleteEvent(
      event.id,
      withExpenses: removal == EventRemoval.deleteExpenses,
    );
  }

  /// What was spent, on the same night sky as on the list of events.
  Widget _summary(ExpenseEvent event, int spent, DateTime today) {
    final budget = event.budgetPaisa;
    final allowance = eventAllowance(event, spent, today);
    const soft = TextStyle(color: Color(0xD9FFFFFF), fontSize: 13);

    return GradientCard(
      colors: eventColors,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(eventWhen(event, today), style: soft),
          Text(
            '${formatTaka(spent)} spent',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 32,
              fontWeight: FontWeight.w700,
            ),
          ),
          if (budget != null) ...[
            const SizedBox(height: 8),
            BudgetBar(spent: spent, budget: budget),
            const SizedBox(height: 8),
            Text(
              spent > budget
                  ? '${leftOrOver(spent, budget)} the ${formatTaka(budget)} '
                        'budget'
                  : '${leftOrOver(spent, budget)} of ${formatTaka(budget)}',
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
              ),
            ),
            if (allowance != null)
              Text(
                'About ${formatTaka(allowance.paisa)} a day for the '
                '${allowance.days} days left',
                style: soft,
              ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final list = context.watch<ExpenseList>();
    final event = list.event(widget.id);
    // Deleted: this page is on its way out.
    if (event == null) return const Scaffold();

    final today = DateTime.parse(dateKey(context.read<Clock>()()));
    final spending = summarize([
      for (final e in list.expenses ?? const <Expense>[])
        if (e.eventId == event.id) e,
    ]);
    final shown = spending.byCategory.any((c) => c.$1 == _only) ? _only : null;
    // A new entry is dated today, or the last day of an event that has ended.
    final date = event.end.isBefore(today) ? event.end : today;

    return Scaffold(
      appBar: AppBar(
        title: Text(event.name),
        actions: [
          IconButton(
            tooltip: 'Edit event',
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => unawaited(_edit(event)),
          ),
        ],
      ),
      body: WithButton(
        buttonKey: const Key('add-expense'),
        label: 'Add expense',
        onPressed: () => unawaited(
          openExpenseEditor(context, date: date, eventId: event.id),
        ),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          children: [
            _summary(event, spending.total, today),
            Card(
              child: SwitchListTile(
                title: const Text('Add to the month'),
                subtitle: Text(
                  event.countsInMonth
                      ? 'Counted in the month and its budget'
                      : 'Not in the month',
                ),
                value: event.countsInMonth,
                onChanged: (on) => unawaited(
                  list.updateEvent(event.id, (
                    name: event.name,
                    start: event.start,
                    end: event.end,
                    budgetPaisa: event.budgetPaisa,
                    countsInMonth: on,
                  )),
                ),
              ),
            ),
            if (spending.days.isEmpty)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Nothing added yet. Tap Add expense.',
                  textAlign: TextAlign.center,
                ),
              )
            else ...[
              CategoryChips(
                byCategory: spending.byCategory,
                selected: shown,
                onSelect: (category) => setState(() => _only = category),
                when: event.name,
              ),
              ...expensesByDay(context, spending.days, today, only: shown),
            ],
          ],
        ),
      ),
    );
  }
}
