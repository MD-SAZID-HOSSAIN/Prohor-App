import 'package:adhan_dart/adhan_dart.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prayer_app/data/models.dart';
import 'package:prayer_app/data/settings.dart';
import 'package:prayer_app/services/prayer_times.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;

const dhaka = AppSettings(
  locationName: 'Dhaka',
  latitude: 23.7115,
  longitude: 90.4111,
  timeZone: 'Asia/Dhaka',
);

List<DateTime> all(DayTimes t) => [
  t.fajr,
  t.sunrise,
  t.dhuhr,
  t.asr,
  t.maghrib,
  t.isha,
];

void main() {
  setUpAll(tz_data.initializeTimeZones);

  test('times are Dhaka local, on the asked day, in order, all year', () {
    for (var day = DateTime(2027); day.year == 2027;) {
      final times = computeDayTimes(day, dhaka);

      for (final time in all(times)) {
        expect(time.timeZoneOffset, const Duration(hours: 6));
        expect(
          [time.year, time.month, time.day],
          [day.year, day.month, day.day],
          reason: '$day',
        );
        expect(time.second, 0);
      }
      for (var i = 1; i < 6; i++) {
        expect(
          all(times)[i].isAfter(all(times)[i - 1]),
          isTrue,
          reason: '$day',
        );
      }
      day = DateTime(day.year, day.month, day.day + 1);
    }
  });

  test('only the calendar day matters, not the time of day', () {
    final justAfterMidnight = computeDayTimes(
      DateTime(2027, 3, 10, 0, 5),
      dhaka,
    );
    final justBeforeMidnight = computeDayTimes(
      DateTime(2027, 3, 10, 23, 55),
      dhaka,
    );

    expect(all(justAfterMidnight), all(justBeforeMidnight));
  });

  test('an adjustment moves only its own prayer', () {
    final day = DateTime(2027, 1, 15);
    final base = computeDayTimes(day, dhaka);
    final adjusted = computeDayTimes(
      day,
      dhaka.copyWith(adjustments: {PrayerSlot.maghrib: 3}),
    );

    expect(adjusted.maghrib, base.maghrib.add(const Duration(minutes: 3)));
    expect(adjusted.fajr, base.fajr);
    expect(adjusted.dhuhr, base.dhuhr);
    expect(adjusted.isha, base.isha);
  });

  test('Hanafi Asr is later than Shafi Asr', () {
    final day = DateTime(2027, 6, 1);

    final hanafi = computeDayTimes(day, dhaka);
    final shafi = computeDayTimes(day, dhaka.copyWith(madhab: Madhab.shafi));

    expect(hanafi.asr.isAfter(shafi.asr), isTrue);
  });

  test('a location further east has earlier times', () {
    final day = DateTime(2027, 1, 15);

    final sylhet = computeDayTimes(
      day,
      dhaka.copyWith(latitude: 23.7115, longitude: 91.87),
    );

    expect(
      sylhet.maghrib.isBefore(computeDayTimes(day, dhaka).maghrib),
      isTrue,
    );
  });

  test('every offered method can be calculated', () {
    for (final method in offeredMethods) {
      final times = computeDayTimes(
        DateTime(2027, 1, 15),
        dhaka.copyWith(method: method),
      );
      expect(times.isha.isAfter(times.maghrib), isTrue, reason: method.name);
    }
  });
}
