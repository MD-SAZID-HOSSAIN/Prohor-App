import 'dart:async';

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../data/dates.dart';
import '../data/models.dart';
import '../prayer_marks.dart';
import '../reminder_list.dart';
import '../services/notification_plan.dart';
import '../services/prayer_times.dart';
import '../task_list.dart';
import '../widgets/adhan_status.dart';
import '../widgets/every_second.dart';

/// The next prayer, today's five to tick off, the next reminder and today's
/// tasks.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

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
        title: Text(prayerName(slot)),
        subtitle: Text(
          status == PrayerStatus.missed
              ? '${clock.format(time)} · Missed'
              : clock.format(time),
        ),
        value: status == PrayerStatus.prayed,
        onChanged: open
            ? (ticked) => unawaited(
                marks.set(today, slot, ticked! ? PrayerStatus.prayed : null),
              )
            : null,
      );
    }

    final tomorrow = next.time.day != today.day;
    return Scaffold(
      appBar: AppBar(title: Text(settings.locationName)),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          const AdhanStatus(),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  Text(
                    'Next: ${prayerName(next.slot)}',
                    style: text.titleLarge,
                  ),
                  Text(
                    '${tomorrow ? 'Tomorrow, ' : ''}${clock.format(next.time)}',
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'in ${formatCountdown(next.time.difference(now))}',
                    style: text.displaySmall,
                  ),
                ],
              ),
            ),
          ),
          Card(
            child: Column(
              children: [for (final slot in dailyPrayers) row(slot)],
            ),
          ),
          // Both are given the time, so that they change as it passes.
          _NextReminder(now: now),
          _TodayTasks(today: dateKey(now)),
        ],
      ),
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

    return Card(
      child: upcoming.isEmpty
          ? const ListTile(title: Text('No upcoming reminders'))
          : ListTile(
              leading: const Icon(Icons.alarm),
              title: Text(upcoming.first.$1.title),
              subtitle: Text(
                'Reminder, '
                '${DateFormat('EEE d MMM').format(upcoming.first.$2)} at '
                '${DateFormat('h:mm a').format(upcoming.first.$2)}',
              ),
            ),
    );
  }
}

/// Open tasks, and the ones finished today so they can be undone.
class _TodayTasks extends StatelessWidget {
  const _TodayTasks({required this.today});

  final String today;

  @override
  Widget build(BuildContext context) {
    final tasks = context.watch<TaskList>();
    final shown = [
      for (final todo in tasks.todos ?? <Todo>[])
        if (!todo.completed || dateKey(todo.completedAt!) == today) todo,
    ];

    return Card(
      child: Column(
        children: [
          ListTile(
            title: Text(
              'Tasks',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            subtitle: shown.isEmpty ? const Text('No open tasks') : null,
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
              value: todo.completed,
              onChanged: (done) =>
                  unawaited(tasks.setCompleted(todo.id, done!)),
            ),
        ],
      ),
    );
  }
}
