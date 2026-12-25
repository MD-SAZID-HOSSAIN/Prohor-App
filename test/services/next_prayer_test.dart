import 'package:flutter_test/flutter_test.dart';
import 'package:prayer_app/data/models.dart';
import 'package:prayer_app/data/settings.dart';
import 'package:prayer_app/services/prayer_times.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

const dhaka = AppSettings(
  locationName: 'Dhaka',
  latitude: 23.7104,
  longitude: 90.4074,
  timeZone: 'Asia/Dhaka',
  adjustments: islamicFoundationMargins,
);

tz.TZDateTime at(int month, int day, int hour, [int minute = 0]) =>
    tz.TZDateTime(tz.getLocation('Asia/Dhaka'), 2026, month, day, hour, minute);

void main() {
  setUpAll(tz_data.initializeTimeZones);

  test('before Fajr the next prayer is today\'s Fajr', () {
    final next = nextPrayer(at(12, 25, 3), dhaka);

    expect(next.slot, PrayerSlot.fajr);
    expect(next.time, computeDayTimes(at(12, 25, 0), dhaka).fajr);
  });

  test('sunrise is not a prayer', () {
    expect(nextPrayer(at(12, 25, 6), dhaka).slot, PrayerSlot.dhuhr);
  });

  test('once a prayer has started, the following one is next', () {
    final dhuhr = computeDayTimes(at(12, 25, 0), dhaka).dhuhr;

    expect(nextPrayer(dhuhr, dhaka).slot, PrayerSlot.asr);
  });

  test('after Isha the next prayer is the next day\'s Fajr', () {
    final next = nextPrayer(at(12, 25, 22), dhaka);

    expect(next.slot, PrayerSlot.fajr);
    expect(next.time.day, 26);
    expect(next.time, computeDayTimes(at(12, 26, 0), dhaka).fajr);
  });

  test('after Isha on the last day of the year it crosses into January', () {
    final next = nextPrayer(at(12, 31, 23), dhaka);

    expect((next.time.year, next.time.month, next.time.day), (2027, 1, 1));
  });

  test('today is the date in the saved time zone', () {
    // 20:00 UTC is 02:00 the next day in Dhaka.
    final now = DateTime.utc(2026, 12, 25, 20);

    expect(calendarDay(now, 'Asia/Dhaka'), DateTime(2026, 12, 26));
  });

  test('a countdown is written as hours, minutes and seconds', () {
    expect(
      formatCountdown(const Duration(hours: 2, minutes: 1, seconds: 5)),
      '2:01:05',
    );
    expect(formatCountdown(const Duration(seconds: 59)), '0:00:59');
  });
}
