import 'package:flutter_test/flutter_test.dart';
import 'package:prayer_app/main.dart' show followPhoneTimeZone;
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

void main() {
  setUpAll(tz_data.initializeTimeZones);

  test('the app follows the phone to another time zone', () async {
    tz.setLocalLocation(tz.getLocation('Asia/Dhaka'));

    final zone = await followPhoneTimeZone(() async => 'Asia/Dubai');

    expect((zone, tz.local.name), ('Asia/Dubai', 'Asia/Dubai'));
  });
}
