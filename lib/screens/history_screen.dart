import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../data/history.dart';
import '../prayer_marks.dart';
import '../services/prayer_times.dart';
import '../widgets/common.dart';

/// How many prayers were marked, by month and by day.
class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  late final Future<List<MonthHistory>> _months = _load();

  Future<List<MonthHistory>> _load() async {
    final settings = context.read<AppState>().settings!;
    final today = calendarDay(context.read<Clock>()(), settings.timeZone);
    final marks = await context.read<PrayerMarks>().upTo(today);
    return summarizeByMonth(marks);
  }

  String _counts(int prayed, int missed) => '$prayed prayed, $missed missed';

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('History')),
    body: FutureBuilder(
      future: _months,
      builder: (context, snapshot) {
        final months = snapshot.data;
        if (snapshot.hasError) {
          return const Center(child: Text('Could not read your history'));
        }
        if (months == null) return const SizedBox.shrink();
        if (months.isEmpty) {
          return const EmptyState(
            icon: Icons.history,
            title: 'No prayers marked yet',
            hint: 'Tick a prayer on Home and it is counted here.',
          );
        }
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          children: [
            for (final month in months)
              Card(
                child: ExpansionTile(
                  shape: const Border(),
                  title: Text(DateFormat('MMMM y').format(month.month)),
                  subtitle: Text(_counts(month.prayed, month.missed)),
                  children: [
                    for (final day in month.days)
                      ListTile(
                        title: Text(DateFormat('EEE d MMM').format(day.day)),
                        subtitle: Text(_counts(day.prayed, day.missed)),
                      ),
                  ],
                ),
              ),
          ],
        );
      },
    ),
  );
}
