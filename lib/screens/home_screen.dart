import 'dart:async';

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../data/dates.dart';
import '../data/due.dart';
import '../data/event_rules.dart';
import '../data/expense_summary.dart';
import '../data/models.dart';
import '../data/money.dart';
import '../expense_list.dart';
import '../prayer_marks.dart';
import '../reminder_list.dart';
import '../services/notification_plan.dart';
import '../services/prayer_times.dart';
import '../task_list.dart';
import '../widgets/adhan_status.dart';
import '../widgets/common.dart';
import '../widgets/every_second.dart';
import '../widgets/prayer_icons.dart';
import '../widgets/sky_hero.dart';
import 'event_screen.dart';
import 'expense_editor.dart';

/// The next prayer, today's five to tick off, the next reminder and today's
/// tasks.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.onSettings});

  final VoidCallback onSettings;

  @override
  Widget build(BuildContext context) => EverySecond(builder: _page);

  Widget _page(BuildContext context) {
    final settings = context.watch<AppState>().settings!;
    final marks = context.watch<PrayerMarks>();
    final now = context.read<Clock>()();
    final today = calendarDay(now, settings.timeZone);
    final times = computeDayTimes(today, settings);
    final next = nextPrayer(now, settings);
    final text = Theme.of(context).textTheme;
    final clock = DateFormat('h:mm a');
    unawaited(marks.load(today));

    Widget row(PrayerSlot slot) {
      final time = times.of(slot);
      final status = marks.status(today, slot);
      final open = !time.isAfter(now) && marks.isLoaded(today);
      return CheckboxListTile(
        dense: true,
        visualDensity: const VisualDensity(vertical: -2),
        secondary: Icon(prayerIcon(slot), size: 22),
        title: Row(
          children: [
            Expanded(
              // "Missed" goes under the name only if there is no room beside.
              child: Wrap(
                spacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    prayerName(slot),
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (status == PrayerStatus.missed)
                    Text(
                      'Missed',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                ],
              ),
            ),
            Text(clock.format(time)),
          ],
        ),
        value: status == PrayerStatus.prayed,
        onChanged: open
            ? (ticked) => unawaited(
                marks.set(today, slot, ticked! ? PrayerStatus.prayed : null),
              )
            : null,
      );
    }

    final prayed = dailyPrayers
        .where((slot) => marks.status(today, slot) == PrayerStatus.prayed)
        .length;
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 60,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(settings.locationName),
            Text(
              DateFormat('EEEE, d MMMM').format(today),
              style: text.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Settings',
            icon: const Icon(Icons.settings_outlined),
            onPressed: onSettings,
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        children: [
          const AdhanStatus(),
          SkyHero(
            now: now,
            times: times,
            marks: {
              for (final slot in dailyPrayers) slot: marks.status(today, slot),
            },
            next: next,
            nextIsTomorrow: next.time.day != today.day,
          ),
          const AdhanUntil(),
          SectionCard(
            title: "Today's prayers",
            icon: Icons.mosque,
            trailing: Text('$prayed of ${dailyPrayers.length} prayed'),
            children: [for (final slot in dailyPrayers) row(slot)],
          ),
          // These are given the time, so that they change as it passes.
          _TodayTasks(today: DateTime.parse(dateKey(now))),
          _NextReminder(now: now),
          _Spending(today: DateTime.parse(dateKey(now))),
        ],
      ),
    );
  }
}

class _Spending extends StatelessWidget {
  const _Spending({required this.today});

  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final list = context.watch<ExpenseList>();
    final expenses = list.expenses ?? <Expense>[];
    final split = splitByBudget(expenses, list.events);
    final month = summarizeMonth(split.counted, today).total;
    final apart = summarizeMonth(split.apart, today).total;
    // Today's figure follows the same rule as the month's.
    final todayIn = spentOn(split.counted, today);
    final todayApart = spentOn(split.apart, today);
    final running = [
      for (final e in list.events)
        if (eventStatus(e, today) == EventStatus.running) e,
    ];

    String standing(ExpenseEvent event) {
      final spent = sumOf(expenses.where((e) => e.eventId == event.id));
      final budget = event.budgetPaisa;
      if (budget == null) return '${formatTaka(spent)} spent';
      return spent > budget
          ? '${formatTaka(spent - budget)} over'
          : '${formatTaka(budget - spent)} left';
    }

    return SectionCard(
      title: 'Spending',
      icon: Icons.payments,
      children: [
        ListTile(
          title: Text(
            todayApart > 0
                ? 'Spent today ${formatTaka(todayIn)}, '
                      'plus ${formatTaka(todayApart)} in events'
                : 'Spent today ${formatTaka(todayIn)}',
          ),
          subtitle: Text(
            apart > 0
                ? 'This month ${formatTaka(month)}, '
                      'plus ${formatTaka(apart)} in events'
                : 'This month ${formatTaka(month)}',
          ),
          trailing: TextButton(
            onPressed: () => unawaited(openExpenseEditor(context)),
            child: const Text('Add expense'),
          ),
        ),
        for (final event in running)
          ListTile(
            dense: true,
            leading: const Icon(Icons.event),
            title: Text('${event.name}: ${standing(event)}'),
            onTap: () => unawaited(openEvent(context, event.id)),
          ),
      ],
    );
  }
}

class _NextReminder extends StatelessWidget {
  const _NextReminder({required this.now});

  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final reminders = context.watch<ReminderList>().reminders ?? <Reminder>[];
    final upcoming = [
      for (final reminder in reminders)
        if (nextOccurrence(reminder, now) case final at?) (reminder, at),
    ]..sort((a, b) => a.$2.compareTo(b.$2));

    return SectionCard(
      title: 'Next reminder',
      icon: Icons.alarm,
      children: [
        if (upcoming.isEmpty)
          const ListTile(title: Text('No upcoming reminders'))
        else
          ListTile(
            title: Text(upcoming.first.$1.title),
            subtitle: Text(
              'Reminder, '
              '${DateFormat('EEE d MMM').format(upcoming.first.$2)} at '
              '${DateFormat('h:mm a').format(upcoming.first.$2)}',
            ),
          ),
      ],
    );
  }
}

/// What is due now: overdue, today's and undated tasks, and the ones finished
/// today so they can be undone.
class _TodayTasks extends StatelessWidget {
  const _TodayTasks({required this.today});

  final DateTime today;

  static const _shownSections = [
    TaskSection.overdue,
    TaskSection.today,
    TaskSection.noDate,
  ];

  @override
  Widget build(BuildContext context) {
    final tasks = context.watch<TaskList>();
    final todos = tasks.todos ?? <Todo>[];
    TaskSection section(Todo todo) => sectionFor(todo.due?.date, today);
    final open = todos.where((todo) => !todo.completed);
    final shown = [
      for (final wanted in _shownSections)
        ...open.where((todo) => section(todo) == wanted),
      ...todos.where(
        (todo) =>
            todo.completed && dateKey(todo.completedAt!) == dateKey(today),
      ),
    ];
    final planned = open
        .where((todo) => !_shownSections.contains(section(todo)))
        .length;

    return SectionCard(
      title: 'Tasks',
      icon: Icons.checklist,
      children: [
        if (shown.isEmpty)
          ListTile(
            title: Text(planned > 0 ? 'Nothing due today' : 'No open tasks'),
          ),
        for (final todo in shown)
          CheckboxListTile(
            controlAffinity: ListTileControlAffinity.leading,
            title: Text(
              todo.title,
              style: todo.completed
                  ? const TextStyle(decoration: TextDecoration.lineThrough)
                  : null,
            ),
            subtitle: !todo.completed && section(todo) == TaskSection.overdue
                ? Text(
                    'Overdue',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  )
                : null,
            value: todo.completed,
            onChanged: (done) => unawaited(tasks.setCompleted(todo.id, done!)),
          ),
        if (planned > 0) ListTile(title: Text('$planned more planned')),
      ],
    );
  }
}
