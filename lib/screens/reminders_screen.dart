import 'dart:async';

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../data/dates.dart';
import '../data/models.dart';
import '../reminder_list.dart';
import '../services/notification_plan.dart';
import '../services/overview.dart';
import '../services/prayer_times.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/confirm_delete.dart';
import '../widgets/day_timeline.dart';
import '../widgets/every_second.dart';
import '../widgets/reminder_sheet.dart';
import '../widgets/weekdays.dart';

/// The next reminder, today between the prayers, and what comes later.
class RemindersScreen extends StatelessWidget {
  const RemindersScreen({super.key});

  Future<void> _edit(BuildContext context, [Reminder? existing]) async {
    final reminders = context.read<ReminderList>();
    final clock = context.read<Clock>();
    final settings = context.read<AppState>().settings!;
    final details = await showModalBottomSheet<ReminderDetails>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) =>
          ReminderSheet(clock: clock, settings: settings, existing: existing),
    );
    if (details == null) return;
    final (:title, :remindAt, :repeat, :delete) = details;
    if (existing == null) {
      await reminders.add(title: title, remindAt: remindAt, repeat: repeat);
    } else if (!delete) {
      await reminders.update(
        existing.id,
        title: title,
        remindAt: remindAt,
        repeat: repeat,
      );
    } else {
      if (!context.mounted) return;
      final sure = await confirmDelete(
        context,
        heading: 'Delete reminder?',
        name: existing.title,
      );
      if (sure) await reminders.delete(existing.id);
    }
  }

  @override
  // A reminder can pass, and the day change, while the screen is open.
  Widget build(BuildContext context) => EverySecond(
    builder: (context) {
      // Reminders are times on this phone's clock.
      final now = context.read<Clock>()().toLocal();
      final today = DateTime(now.year, now.month, now.day);
      return Scaffold(
        appBar: datedAppBar(context, 'Reminders', today),
        floatingActionButton: FloatingActionButton(
          tooltip: 'Add reminder',
          onPressed: () => unawaited(_edit(context)),
          child: const Icon(Icons.add),
        ),
        body: _body(context, now, today),
      );
    },
  );

  Widget _body(BuildContext context, DateTime now, DateTime today) {
    final reminders = context.watch<ReminderList>().reminders;
    if (reminders == null) return const SizedBox.shrink();
    if (reminders.isEmpty) {
      return const EmptyState(
        icon: Icons.alarm,
        title: 'No reminders yet',
        hint: 'Tap + to be reminded once, every day or every week.',
      );
    }

    final settings = context.watch<AppState>().settings!;
    final times = computeDayTimes(
      calendarDay(now, settings.timeZone),
      settings,
    );
    // Soonest first.
    final upcoming = [
      for (final r in reminders)
        if (nextOccurrence(r, now) case final at?) (r, at),
    ]..sort((a, b) => a.$2.compareTo(b.$2));
    final todays = [
      for (final r in reminders)
        if (occurrenceOn(r, today) case final at?) (r, at),
    ];
    final later = [
      for (final (r, at) in upcoming)
        if (occurrenceOn(r, today) == null) (r, at),
    ];
    final passed = [
      for (final r in reminders)
        if (nextOccurrence(r, now) == null && occurrenceOn(r, today) == null) r,
    ];
    final colors = Theme.of(context).colorScheme;
    void edit(Reminder reminder) => unawaited(_edit(context, reminder));

    Widget heading(String label) => Padding(
      padding: const EdgeInsets.fromLTRB(4, 14, 4, 6),
      child: Text(
        label,
        style: Theme.of(context).textTheme.titleSmall
            ?.copyWith(fontWeight: FontWeight.w700),
      ),
    );

    return ListView(
      // Room for the add button under the last row.
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 88),
      children: [
        if (upcoming.isNotEmpty)
          _NextCard(
            key: const Key('next-reminder'),
            now: now,
            reminder: upcoming.first.$1,
            at: upcoming.first.$2,
            onTap: () => edit(upcoming.first.$1),
          ),
        heading('Your day'),
        DayTimeline(
          key: const Key('your-day'),
          now: now,
          times: times,
          reminders: todays,
          onTap: edit,
        ),
        if (later.isNotEmpty) ...[
          heading('Coming up'),
          Column(
            key: const Key('coming-up'),
            children: [
              for (final (r, at) in later)
                _UpcomingCard(reminder: r, at: at, onTap: () => edit(r)),
            ],
          ),
        ],
        if (passed.isNotEmpty) ...[
          heading('Passed'),
          Column(
            key: const Key('passed'),
            children: [
              for (final r in passed)
                Card(
                  margin: const EdgeInsets.symmetric(vertical: 4),
                  child: ListTile(
                    title: Text(
                      r.title,
                      style: TextStyle(color: colors.onSurfaceVariant),
                    ),
                    subtitle: Text(
                      DateFormat('EEE d MMM, h:mm a').format(r.remindAt),
                    ),
                    onTap: () => edit(r),
                  ),
                ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Text(
              'Passed one-time reminders are deleted after 3 days.',
              style: TextStyle(color: colors.onSurfaceVariant),
            ),
          ),
        ],
      ],
    );
  }
}

/// 'once', 'every day' or 'every Friday'.
String _repeats(Reminder reminder, DateTime at) => switch (reminder.repeat) {
  ReminderRepeat.none => 'once',
  ReminderRepeat.daily => 'every day',
  ReminderRepeat.weekly => 'every ${DateFormat('EEEE').format(at)}',
};

class _NextCard extends StatelessWidget {
  const _NextCard({
    super.key,
    required this.now,
    required this.reminder,
    required this.at,
    required this.onTap,
  });

  final DateTime now;
  final Reminder reminder;
  final DateTime at;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final soft = Colors.white.withValues(alpha: 0.85);
    final tomorrow = DateTime(now.year, now.month, now.day + 1);
    final time = DateFormat('h:mm a').format(at);
    final when = dateKey(at) == dateKey(now)
        ? time
        : dateKey(at) == dateKey(tomorrow)
        ? 'Tomorrow $time'
        : '${DateFormat('EEE d MMM').format(at)} $time';

    return GradientCard(
      colors: const [Color(0xFF1B2350), Color(0xFF3A4592)],
      onTap: onTap,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Next reminder',
                  style: TextStyle(fontSize: 13, color: soft),
                ),
                Text(
                  reminder.title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  '$when, ${_repeats(reminder, at)}',
                  style: TextStyle(fontSize: 13, color: soft),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Text(
            untilText(now, at),
            style: const TextStyle(
              color: AppColors.marigold,
              fontSize: 24,
              fontWeight: FontWeight.w300,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

/// A reminder for a later day, with its date to the side.
class _UpcomingCard extends StatelessWidget {
  const _UpcomingCard({
    required this.reminder,
    required this.at,
    required this.onTap,
  });

  final Reminder reminder;
  final DateTime at;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 4),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              DateBlock(date: at),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      reminder.title,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      '${DateFormat('h:mm a').format(at)}, '
                      '${_repeats(reminder, at)}',
                      style: TextStyle(
                        fontSize: 13,
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                    if (reminder.repeat == ReminderRepeat.weekly) ...[
                      const SizedBox(height: 6),
                      Weekdays(day: at.weekday),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
