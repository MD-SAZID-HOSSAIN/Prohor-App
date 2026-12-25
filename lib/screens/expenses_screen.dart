import 'dart:async';

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../data/dates.dart';
import '../data/event_rules.dart';
import '../data/expense_summary.dart';
import '../data/models.dart';
import '../expense_list.dart';
import '../widgets/budget_sheet.dart';
import '../widgets/common.dart';
import '../widgets/event_cards.dart';
import '../widgets/every_second.dart';
import '../widgets/expense_lists.dart';
import '../widgets/expense_sheets.dart';
import '../widgets/month_cards.dart';
import 'day_screen.dart';
import 'event_editor.dart';
import 'event_screen.dart';
import 'expense_editor.dart';

/// A month's spending, or the events.
class ExpensesScreen extends StatefulWidget {
  const ExpensesScreen({super.key});

  @override
  State<ExpensesScreen> createState() => _ExpensesScreenState();
}

class _ExpensesScreenState extends State<ExpensesScreen> {
  var _showEvents = false;

  /// Counted from this month, so that it stays current past midnight.
  var _monthsBack = 0;

  /// Set while the entries of one category are shown.
  ExpenseCategory? _only;

  DateTime get _today => DateTime.parse(dateKey(context.read<Clock>()()));

  Future<void> _openDay(DateTime day) =>
      Navigator.of(context)
          .push(MaterialPageRoute<void>(builder: (_) => DayScreen(day: day)));

  Future<void> _lookAtDay() async {
    final today = _today;
    final day = await showDatePicker(
      context: context,
      initialDate: today,
      firstDate: DateTime(today.year - 10),
      lastDate: today,
    );
    if (day != null && mounted) await _openDay(day);
  }

  void _move(int months) => setState(() {
    _monthsBack += months;
    _only = null;
  });

  Future<void> _editBudget(DateTime month, int? current, int spent) async {
    final list = context.read<ExpenseList>();
    final over = _monthsBack > 0;
    final paisa = await showSheet<int>(
      context,
      BudgetSheet(
        month: month,
        current: current,
        spent: spent,
        onlyThisMonth: over,
      ),
    );
    if (paisa == null) return;
    await list.setBudget(month, paisa == 0 ? null : paisa, onlyThisMonth: over);
  }

  @override
  Widget build(BuildContext context) => EverySecond(builder: _page);

  Widget _page(BuildContext context) {
    final list = context.watch<ExpenseList>();
    final expenses = list.expenses;
    final today = _today;

    return Scaffold(
      appBar: datedAppBar(
        context,
        'Expenses',
        today,
        actions: [
          if (!_showEvents)
            IconButton(
              tooltip: 'Look at a day',
              icon: const Icon(Icons.calendar_today_outlined),
              onPressed: () => unawaited(_lookAtDay()),
            ),
        ],
      ),
      body: WithButton(
        buttonKey: Key(_showEvents ? 'new-event' : 'add-expense'),
        label: _showEvents ? 'New event' : 'Add expense',
        onPressed: () => unawaited(
          _showEvents ? openEventEditor(context) : openExpenseEditor(context),
        ),
        child: ListView(
          key: const Key('expense-list'),
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          children: [
            SegmentedButton<bool>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: false, label: Text('Month')),
                ButtonSegment(value: true, label: Text('Events')),
              ],
              selected: {_showEvents},
              onSelectionChanged: (choice) =>
                  setState(() => _showEvents = choice.single),
            ),
            if (expenses != null)
              if (_showEvents)
                ..._events(context, list, expenses, today)
              else
                ..._month(context, list, expenses, today),
          ],
        ),
      ),
    );
  }

  List<Widget> _month(
    BuildContext context,
    ExpenseList list,
    List<Expense> expenses,
    DateTime today,
  ) {
    final month = DateTime(today.year, today.month - _monthsBack);
    final current = _monthsBack == 0;
    // The month holds only what belongs to it: an event's costs are left out
    // unless the event is added to the month.
    final split = splitByBudget(expenses, list.events);
    final spending = summarizeMonth(split.counted, month);
    final apart = summarizeMonth(split.apart, month).total;
    final shown = spending.byCategory.any((c) => c.$1 == _only) ? _only : null;
    final budget = list.budget(month);
    final week = lastSevenDays(split.counted, today);

    Widget note(String message) => Padding(
      padding: const EdgeInsets.all(24),
      child: Text(message, textAlign: TextAlign.center),
    );

    return [
      MonthCard(
        month: month,
        spent: spending.total,
        budget: budget,
        apart: apart,
        today: current ? today : null,
        onPrevious: () => _move(1),
        onNext: current ? null : () => _move(-1),
        onBudget: () => unawaited(_editBudget(month, budget, spending.total)),
        onEvents: () => setState(() => _showEvents = true),
      ),
      if (current && week.any((day) => day.$2 > 0))
        WeekCard(week: week, onDay: (day) => unawaited(_openDay(day))),
      if (expenses.isEmpty)
        const EmptyState(
          icon: Icons.payments,
          title: 'No expenses yet',
          hint: 'Tap Add expense to note your first.',
        )
      else if (spending.days.isEmpty)
        note(
          apart > 0
              ? 'Only event costs this month.'
              : 'Nothing spent this month.',
        )
      else ...[
        CategoryChips(
          byCategory: spending.byCategory,
          selected: shown,
          onSelect: (category) => setState(() => _only = category),
          when: DateFormat('MMMM y').format(month),
        ),
        ...expensesByDay(context, spending.days, today, only: shown),
      ],
    ];
  }

  List<Widget> _events(
    BuildContext context,
    ExpenseList list,
    List<Expense> expenses,
    DateTime today,
  ) {
    if (list.events.isEmpty) {
      return const [
        EmptyState(
          icon: Icons.event,
          title: 'No events yet',
          hint: 'For a trip, a wedding or a single day.',
        ),
      ];
    }

    final widgets = <Widget>[];
    for (final (status, heading) in const [
      (EventStatus.running, 'Happening now'),
      (EventStatus.comingUp, 'Coming up'),
      (EventStatus.past, 'Past'),
    ]) {
      // Coming up: soonest first. The others keep the latest first.
      var events = [
        for (final e in list.events)
          if (eventStatus(e, today) == status) e,
      ];
      if (status == EventStatus.comingUp) events = events.reversed.toList();
      if (events.isEmpty) continue;
      widgets.add(
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 14, 4, 2),
          child: Text(
            heading,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
      );
      for (final event in events) {
        final spent = sumOf(expenses.where((e) => e.eventId == event.id));
        void open() => unawaited(openEvent(context, event.id));
        widgets.add(
          status == EventStatus.running
              ? RunningEventCard(
                  key: Key('event-${event.id}'),
                  event: event,
                  spent: spent,
                  today: today,
                  onTap: open,
                )
              : EventRow(
                  key: Key('event-${event.id}'),
                  event: event,
                  spent: spent,
                  today: today,
                  onTap: open,
                ),
        );
      }
    }
    return widgets;
  }
}
