import 'package:adhan_dart/adhan_dart.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prayer_app/data/models.dart';
import 'package:prayer_app/data/settings.dart';

import 'test_prefs.dart';

void main() {
  test('there are no settings before the first run', () async {
    expect((await openTestStore()).load(), isNull);
  });

  test('saved settings load back unchanged', () async {
    final store = await openTestStore();
    const settings = AppSettings(
      locationName: 'Sylhet',
      latitude: 24.8898,
      longitude: 91.8698,
      timeZone: 'Asia/Dhaka',
      method: CalculationMethod.muslimWorldLeague,
      madhab: Madhab.shafi,
      adjustments: {PrayerSlot.fajr: 2, PrayerSlot.maghrib: -3},
    );

    await store.save(settings);

    expect(store.load(), settings);
  });

  test('the defaults are Karachi, Hanafi and no adjustment', () {
    const settings = AppSettings(
      locationName: 'Dhaka',
      latitude: 23.7115,
      longitude: 90.4111,
      timeZone: 'Asia/Dhaka',
    );

    expect(settings.method, CalculationMethod.karachi);
    expect(settings.madhab, Madhab.hanafi);
    expect(settings.adjustments, isEmpty);
  });
}
