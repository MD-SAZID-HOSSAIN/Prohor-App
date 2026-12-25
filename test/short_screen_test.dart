import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;

import 'expense_actions.dart';
import 'home_screen_test.dart' show dhakaTime;
import 'pump_app.dart';
import 'services/next_prayer_test.dart' show dhaka;

/// Half a phone, as when the screen is split between two apps. An overflow is
/// reported as an error, which fails the test by itself.
Future<void> shorten(WidgetTester tester, {double keyboard = 0}) async {
  tester.view.physicalSize = const Size(1080, 1100);
  tester.view.devicePixelRatio = 2.75;
  tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(tz_data.initializeTimeZones);

  test('the app stays upright when the phone is turned', () {
    expect(
      File('android/app/src/main/AndroidManifest.xml').readAsStringSync(),
      contains('android:screenOrientation="portrait"'),
    );
  });

  testWidgets('empty screens fit in little room', (tester) async {
    await pumpApp(tester, settings: dhaka, now: () => dhakaTime(10));
    await openTab(tester, 'Tasks');
    await shorten(tester);
    expect(find.text('No tasks yet'), findsOneWidget);

    await openTab(tester, 'Reminders');
    expect(find.text('No reminders yet'), findsOneWidget);
  });

  for (final key in ['note', 'qty']) {
    testWidgets('the $key box fits above the keyboard', (tester) async {
      await pumpApp(tester, settings: dhaka, now: () => dhakaTime(10));
      await openTab(tester, 'Expenses');
      await tapAndSettle(tester, addExpenseButton());
      await openExtra(tester, key);

      await shorten(tester, keyboard: 500);

      await tester.ensureVisible(button('Done'));
      await tester.pumpAndSettle();
      await tapAndSettle(tester, button('Done'));
    });
  }
}
