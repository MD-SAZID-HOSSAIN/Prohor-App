import 'dart:async';

import 'package:adhan_dart/adhan_dart.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../data/models.dart';
import '../data/settings.dart';
import '../prayer_marks.dart';
import '../services/prayer_times.dart';
import '../widgets/every_second.dart';
import 'history_screen.dart';

/// One day at a time, to mark prayers, or the week ahead.
class PrayersScreen extends StatefulWidget {
  const PrayersScreen({super.key});

  @override
  State<PrayersScreen> createState() => _PrayersScreenState();
}

class _PrayersScreenState extends State<PrayersScreen> {
  var _week = false;

  /// Counted from today, so that "today" stays today past midnight.
  var _daysBack = 0;

  @override
  Widget build(BuildContext context) => EverySecond(builder: _page);

  Widget _page(BuildContext context) {
    final settings = context.watch<AppState>().settings!;
    final now = context.read<Clock>()();
    final today = calendarDay(now, settings.timeZone);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Prayers'),
        actions: [
          IconButton(
            tooltip: 'History',
            icon: const Icon(Icons.history),
            onPressed: () => unawaited(
              Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const HistoryScreen()),
              ),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          SegmentedButton<bool>(
            segments: const [
              ButtonSegment(value: false, label: Text('Day')),
              ButtonSegment(value: true, label: Text('Week')),
            ],
            selected: {_week},
            onSelectionChanged: (choice) =>
                setState(() => _week = choice.single),
          ),
          const SizedBox(height: 8),
          if (_week)
            ..._weekView(settings, today)
          else
            ..._dayView(context, settings, today, now),
        ],
      ),
    );
  }

  List<Widget> _dayView(
    BuildContext context,
    AppSettings settings,
    DateTime today,
    DateTime now,
  ) {
    final marks = context.watch<PrayerMarks>();
    final day = DateTime(today.year, today.month, today.day - _daysBack);
    final times = computeDayTimes(day, settings);
    final date = DateFormat(
      day.year == today.year ? 'EEEE, d MMMM' : 'EEEE, d MMMM y',
    ).format(day);
    unawaited(marks.load(day));

    Widget markButton(PrayerSlot slot) {
      final status = marks.status(day, slot);
      final open = !times.of(slot).isAfter(now) && marks.isLoaded(day);
      final (label, icon) = switch (status) {
        null => ('not marked', Icons.radio_button_unchecked),
        PrayerStatus.prayed => ('prayed', Icons.check_circle),
        PrayerStatus.missed => ('missed', Icons.cancel),
      };
      return IconButton(
        tooltip: '${prayerName(slot)}: $label',
        icon: Icon(icon),
        onPressed: open
            ? () => unawaited(marks.set(day, slot, nextStatus(status)))
            : null,
      );
    }

    return [
      Row(
        children: [
          IconButton(
            tooltip: 'Previous day',
            icon: const Icon(Icons.chevron_left),
            onPressed: () => setState(() => _daysBack++),
          ),
          Expanded(
            child: Text(
              _daysBack == 0 ? 'Today, $date' : date,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          IconButton(
            tooltip: 'Next day',
            icon: const Icon(Icons.chevron_right),
            onPressed: _daysBack > 0 ? () => setState(() => _daysBack--) : null,
          ),
        ],
      ),
      Card(
        child: Column(
          children: [
            for (final (name, time, slot) in [
              ('Fajr', times.fajr, PrayerSlot.fajr),
              ('Sunrise', times.sunrise, null),
              ('Dhuhr', times.dhuhr, PrayerSlot.dhuhr),
              ('Asr', times.asr, PrayerSlot.asr),
              ('Maghrib', times.maghrib, PrayerSlot.maghrib),
              ('Isha', times.isha, PrayerSlot.isha),
            ])
              ListTile(
                title: Text(name),
                subtitle: Text(DateFormat('h:mm a').format(time)),
                trailing: slot == null ? null : markButton(slot),
              ),
          ],
        ),
      ),
      const Padding(
        padding: EdgeInsets.all(4),
        child: Text('Tap a circle: prayed, then missed, then clear.'),
      ),
    ];
  }

  List<Widget> _weekView(AppSettings settings, DateTime today) {
    final madhab = settings.madhab == Madhab.hanafi ? 'Hanafi' : 'Shafi';
    return [
      Padding(
        padding: const EdgeInsets.all(4),
        child: Text(
          '${settings.method.displayName}, $madhab Asr\n'
          '${describeAdjustments(settings.adjustments)}',
        ),
      ),
      for (var i = 0; i < 7; i++)
        _DayCard(
          day: DateTime(today.year, today.month, today.day + i),
          isToday: i == 0,
          settings: settings,
        ),
    ];
  }
}

class _DayCard extends StatelessWidget {
  const _DayCard({
    required this.day,
    required this.isToday,
    required this.settings,
  });

  final DateTime day;
  final bool isToday;
  final AppSettings settings;

  @override
  Widget build(BuildContext context) {
    final times = computeDayTimes(day, settings);
    final date = DateFormat('EEEE, d MMMM').format(day);
    final rows = [
      ('Fajr', times.fajr),
      ('Sunrise', times.sunrise),
      ('Dhuhr', times.dhuhr),
      ('Asr', times.asr),
      ('Maghrib', times.maghrib),
      ('Isha', times.isha),
    ];

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              isToday ? 'Today, $date' : date,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            for (final (name, time) in rows)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(name),
                    Text(DateFormat('h:mm a').format(time)),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
