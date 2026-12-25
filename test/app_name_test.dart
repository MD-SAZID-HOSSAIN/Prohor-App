import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;

import 'home_screen_test.dart' show dhakaTime;
import 'pump_app.dart';
import 'services/next_prayer_test.dart' show dhaka;

const name = 'Prohor';

void main() {
  setUpAll(tz_data.initializeTimeZones);

  test('the phone shows the app as Prohor', () {
    final manifest = File('android/app/src/main/AndroidManifest.xml')
        .readAsStringSync();

    expect(manifest, contains('android:label="$name"'));
  });

  testWidgets('the recent apps screen shows the same name', (tester) async {
    await pumpApp(tester, settings: dhaka, now: () => dhakaTime(10));

    expect(tester.widget<MaterialApp>(find.byType(MaterialApp)).title, name);
  });
}
