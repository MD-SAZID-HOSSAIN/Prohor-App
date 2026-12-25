import 'package:flutter_test/flutter_test.dart';
import 'package:prayer_app/data/history.dart';
import 'package:prayer_app/data/models.dart';

void main() {
  const prayed = PrayerStatus.prayed;
  const missed = PrayerStatus.missed;

  test('days are grouped by month, newest first, and counted', () {
    final months = summarizeByMonth({
      '2026-11-30': {PrayerSlot.fajr: prayed},
      '2026-12-01': {PrayerSlot.fajr: prayed, PrayerSlot.asr: missed},
      '2026-12-02': {PrayerSlot.isha: prayed},
    });

    expect(
      [for (final m in months) m.month],
      [DateTime(2026, 12), DateTime(2026, 11)],
    );
    expect((months.first.prayed, months.first.missed), (2, 1));
    expect(
      [for (final d in months.first.days) d.day],
      [DateTime(2026, 12, 2), DateTime(2026, 12, 1)],
    );
  });

  test('witr is not one of the five that are counted', () {
    final months = summarizeByMonth({
      '2026-12-01': {PrayerSlot.witr: prayed},
    });

    expect(months, isEmpty);
  });
}
