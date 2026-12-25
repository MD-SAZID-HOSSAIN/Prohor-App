import 'models.dart';

/// How one day went.
class DayHistory {
  const DayHistory(this.day, this.prayed, this.missed);

  final DateTime day;
  final int prayed;
  final int missed;
}

/// A month's marked days, newest first.
class MonthHistory {
  const MonthHistory(this.month, this.days);

  final DateTime month;
  final List<DayHistory> days;

  int get prayed => days.fold(0, (sum, day) => sum + day.prayed);
  int get missed => days.fold(0, (sum, day) => sum + day.missed);
}

/// Groups marks keyed by 'YYYY-MM-DD' into months, newest first. Only the five
/// daily prayers are counted, not witr.
List<MonthHistory> summarizeByMonth(
  Map<String, Map<PrayerSlot, PrayerStatus>> marks,
) {
  final months = <DateTime, List<DayHistory>>{};
  for (final date in marks.keys.toList()..sort((a, b) => b.compareTo(a))) {
    var prayed = 0;
    var missed = 0;
    for (final MapEntry(key: slot, value: status) in marks[date]!.entries) {
      if (slot == PrayerSlot.witr) continue;
      status == PrayerStatus.prayed ? prayed++ : missed++;
    }
    if (prayed + missed == 0) continue;
    final day = DateTime.parse(date);
    months
        .putIfAbsent(DateTime(day.year, day.month), () => [])
        .add(DayHistory(day, prayed, missed));
  }
  return [
    for (final entry in months.entries) MonthHistory(entry.key, entry.value),
  ];
}
