import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:prayer_app/data/models.dart';
import 'package:prayer_app/data/settings.dart';
import 'package:prayer_app/services/notification_gateway.dart';
import 'package:prayer_app/services/notification_plan.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;

import 'pump_app.dart';
import 'services/fake_gateway.dart';

Future<void> save(WidgetTester tester) async {
  await tester.tap(find.widgetWithText(FilledButton, 'Save'));
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(tz_data.initializeTimeZones);

  testWidgets('first run saves a district and shows the times', (tester) async {
    final state = (await pumpApp(tester)).state;
    expect(find.text('Set up'), findsOneWidget);

    await save(tester);

    expect(state.settings!.locationName, 'Dhaka');
    expect(state.settings!.timeZone, 'Asia/Dhaka');
    expect(state.settings!.adjustments, islamicFoundationMargins);
    expect(find.textContaining('Next: '), findsOneWidget);
    expect(find.widgetWithText(CheckboxListTile, 'Fajr'), findsOneWidget);
  });

  testWidgets('saving schedules adhan and says until when', (tester) async {
    final gateway = FakeGateway();
    await pumpApp(tester, gateway: gateway);
    expect(gateway.pending, isEmpty);

    await save(tester);

    expect(gateway.pending, isNotEmpty);
    expect(find.textContaining('Adhan scheduled until '), findsOneWidget);
    expect(find.textContaining('not allowed'), findsNothing);
  });

  testWidgets('a red banner shows when notifications are off', (tester) async {
    final gateway = FakeGateway()
      ..current = const NotificationAccess(
        notifications: false,
        exactAlarms: true,
        batteryExempt: false,
      );
    await pumpApp(tester, gateway: gateway);
    await save(tester);

    expect(
      find.text('Adhan is off: notifications are not allowed.'),
      findsOneWidget,
    );
    expect(find.text('Battery optimization can delay adhan.'), findsOneWidget);
    // The first save asks, notifications before battery.
    expect(gateway.requests, ['notifications', 'battery']);
  });

  testWidgets('the test button schedules an adhan', (tester) async {
    final gateway = FakeGateway();
    await pumpApp(tester, gateway: gateway);
    await save(tester);
    await openTab(tester, 'Settings');

    await tester.tap(find.text('Test adhan in 2 minutes'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(gateway.pending.keys, contains(testNotificationId));
    expect(find.textContaining('Test adhan at '), findsOneWidget);
  });

  testWidgets('adhan can be switched off', (tester) async {
    final gateway = FakeGateway();
    final state = (await pumpApp(tester, gateway: gateway)).state;

    await tester.tap(find.text('Play adhan'));
    await save(tester);

    expect(state.settings!.adhanEnabled, isFalse);
    expect(
      gateway.pending.values.every(
        (n) => n.kind == NotificationKind.silentPrayer,
      ),
      isTrue,
    );
  });

  testWidgets('minutes can be changed before saving', (tester) async {
    final state = (await pumpApp(tester)).state;
    await tester.tap(find.text('Adjust minutes'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Fajr one minute later'));
    for (var i = 0; i < 3; i++) {
      await tester.tap(find.byTooltip('Maghrib one minute earlier'));
    }
    await tester.pump();
    await save(tester);

    expect(state.settings!.adjustments, {
      PrayerSlot.fajr: 1,
      PrayerSlot.dhuhr: 2,
    });
  });

  testWidgets('a district that is not in the list is not saved', (
    tester,
  ) async {
    final state = (await pumpApp(tester)).state;

    await tester.enterText(find.byType(TextField).first, 'Atlantis');
    // Let the menu filter first, as it does between real keystrokes.
    await tester.pumpAndSettle();
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    await save(tester);

    expect(state.settings, isNull);
    expect(find.text('Pick a district from the list'), findsOneWidget);
  });

  testWidgets('a typed position uses the phone time zone', (tester) async {
    final state = (await pumpApp(tester)).state;
    await tester.tap(find.text('Lat & long'));
    await tester.pumpAndSettle();

    await tester.enterText(find.bySemanticsLabel('Latitude'), '22.5726');
    await tester.enterText(find.bySemanticsLabel('Longitude'), '88.3639');
    await save(tester);

    expect(state.settings!.latitude, 22.5726);
    expect(state.settings!.timeZone, 'Asia/Kolkata');
  });

  testWidgets('an impossible latitude is refused', (tester) async {
    final state = (await pumpApp(tester)).state;
    await tester.tap(find.text('Lat & long'));
    await tester.pumpAndSettle();

    await tester.enterText(find.bySemanticsLabel('Latitude'), '91');
    await tester.enterText(find.bySemanticsLabel('Longitude'), '90');
    await save(tester);

    expect(state.settings, isNull);
    expect(find.text('Enter a number from -60 to 60'), findsOneWidget);
  });

  testWidgets('the settings tab saves and says so', (tester) async {
    final state = (await pumpApp(tester)).state;
    await save(tester);
    await openTab(tester, 'Settings');

    await tester.tap(find.text('Play adhan'));
    await save(tester);

    expect(state.settings!.adhanEnabled, isFalse);
    expect(find.text('Saved'), findsOneWidget);
  });

  testWidgets('cleanup runs again on resume', (tester) async {
    var resumes = 0;
    await pumpApp(tester, onResume: () async => resumes++);
    expect(resumes, 0);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();

    expect(resumes, 1);
  });
}
