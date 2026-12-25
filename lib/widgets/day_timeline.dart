import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../data/models.dart';
import '../services/prayer_times.dart';
import '../theme.dart';

/// Today from Fajr to the last thing in it: the five prayers, the reminders
/// that fall today, and where the day has got to.
class DayTimeline extends StatelessWidget {
  const DayTimeline({
    super.key,
    required this.now,
    required this.times,
    required this.reminders,
    required this.onTap,
  });

  final DateTime now;
  final DayTimes times;

  /// Today's reminders with the time each rings.
  final List<(Reminder, DateTime)> reminders;
  final void Function(Reminder reminder) onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final muted = colors.onSurfaceVariant;
    final amber = Theme.of(context).brightness == Brightness.dark
        ? AppColors.marigold
        : const Color(0xFFD08A0B);

    Widget dot(Color color, double size) => Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color,
        // A ring of the page colour lifts a large dot off the line.
        border: size > 10 ? Border.all(color: colors.surface, width: 3) : null,
      ),
    );

    Widget prayer(PrayerSlot slot) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Text(
        prayerName(slot),
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w700,
          color: colors.primary,
        ),
      ),
    );

    Widget reminder(Reminder item, DateTime at) {
      final passed = !at.isAfter(now);
      final repeat = switch (item.repeat) {
        ReminderRepeat.none => 'Once',
        ReminderRepeat.daily => 'Every day',
        ReminderRepeat.weekly => 'Every ${DateFormat('EEEE').format(at)}',
      };
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Material(
          color: passed
              ? colors.surfaceContainerHighest.withValues(alpha: 0.6)
              : colors.surfaceContainerLow,
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () => onTap(item),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.title,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: passed ? muted : null,
                          ),
                        ),
                        Text(
                          passed ? '$repeat, earlier today' : repeat,
                          style: TextStyle(fontSize: 12, color: muted),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    passed ? Icons.check : Icons.notifications_active_outlined,
                    size: 20,
                    color: passed ? muted : amber,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    final nowLine = Row(
      children: [
        Text(
          'Now',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: colors.error,
          ),
        ),
        const SizedBox(width: 6),
        Expanded(child: Container(height: 1.5, color: colors.error)),
      ],
    );

    final moments = <(DateTime, Widget, Widget)>[
      for (final slot in dailyPrayers)
        (times.of(slot), dot(colors.primary, 8), prayer(slot)),
      for (final (item, at) in reminders)
        (
          at,
          dot(at.isAfter(now) ? AppColors.marigold : colors.outlineVariant, 16),
          reminder(item, at),
        ),
      (now, Icon(Icons.arrow_right, size: 22, color: colors.error), nowLine),
    ]..sort((a, b) => a.$1.compareTo(b.$1));

    return Column(
      children: [
        for (final (i, (at, mark, child)) in moments.indexed)
          _Moment(
            time: DateFormat('h:mm').format(at),
            mark: mark,
            first: i == 0,
            last: i == moments.length - 1,
            child: child,
          ),
      ],
    );
  }
}

/// A time, a mark on the line, and what happens then.
class _Moment extends StatelessWidget {
  const _Moment({
    required this.time,
    required this.mark,
    required this.child,
    required this.first,
    required this.last,
  });

  final String time;
  final Widget mark;
  final Widget child;
  final bool first;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    Widget line(bool shown) => Expanded(
      child: Container(width: 2, color: shown ? colors.outlineVariant : null),
    );
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            // As wide as the time needs at the chosen text size.
            width: MediaQuery.textScalerOf(context).scale(48),
            child: Align(
              alignment: Alignment.centerRight,
              child: Text(
                time,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: colors.onSurfaceVariant,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ),
          SizedBox(
            width: 30,
            child: Stack(
              children: [
                Positioned.fill(
                  child: Column(children: [line(!first), line(!last)]),
                ),
                Center(child: mark),
              ],
            ),
          ),
          Expanded(child: child),
        ],
      ),
    );
  }
}
