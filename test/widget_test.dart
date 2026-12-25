import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:adhan_dart/adhan_dart.dart';
import 'package:prayer_app/data/models.dart';
import 'package:prayer_app/data/settings.dart';
import 'package:prayer_app/services/notification_gateway.dart';
import 'package:prayer_app/services/notification_plan.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;

import 'pump_app.dart';
import 'services/fake_gateway.dart';
import 'services/next_prayer_test.dart' show dhaka;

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
    // Silent messages at prayer times, and the notice to open the app again.
    expect(
      {for (final n in gateway.pending.values) n.kind},
      {NotificationKind.silentPrayer, NotificationKind.renew},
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

  testWidgets('a position that is not a number is refused', (tester) async {
    final state = (await pumpApp(tester)).state;
    await tester.tap(find.text('Lat & long'));
    await tester.pumpAndSettle();

    await tester.enterText(find.bySemanticsLabel('Latitude'), 'NaN');
    await tester.enterText(find.bySemanticsLabel('Longitude'), '90');
    await save(tester);

    expect(state.settings, isNull);
    expect(find.text('Enter a number from -60 to 60'), findsOneWidget);
  });

  testWidgets('the adhan switch works at once on Settings', (tester) async {
    final gateway = FakeGateway();
    final app = await pumpApp(tester, settings: dhaka, gateway: gateway);
    await openTab(tester, 'Settings');

    await tester.tap(find.text('Play adhan'));
    await tester.pumpAndSettle();

    expect(app.state.settings!.adhanEnabled, isFalse);
    expect([
      for (final n in gateway.pending.values) n.kind,
    ], isNot(contains(NotificationKind.adhan)));
  });

  Future<AppSettings Function()> changeAndGoBack(WidgetTester tester) async {
    final app = await pumpApp(tester, settings: dhaka);
    await openTab(tester, 'Settings');
    await tester.tap(find.text('Shafi'));
    await tester.pump();
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('Save your changes?'), findsOneWidget);
    return () => app.state.settings!;
  }

  testWidgets('leaving with unsaved changes can discard them', (tester) async {
    final settings = await changeAndGoBack(tester);

    await tester.tap(find.text('Discard'));
    await tester.pumpAndSettle();

    expect(find.byType(NavigationBar), findsOneWidget);
    expect(settings().madhab, Madhab.hanafi);
  });

  testWidgets('or save them on the way out', (tester) async {
    final settings = await changeAndGoBack(tester);

    await tester.tap(find.widgetWithText(TextButton, 'Save'));
    await tester.pumpAndSettle();

    expect(find.byType(NavigationBar), findsOneWidget);
    expect(settings().madhab, Madhab.shafi);
  });

  testWidgets('and nothing is asked when nothing changed', (tester) async {
    await pumpApp(tester, settings: dhaka);
    await openTab(tester, 'Settings');

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();

    expect(find.text('Save your changes?'), findsNothing);
    expect(find.byType(NavigationBar), findsOneWidget);
  });

  testWidgets('changes made after saving are not saved with it', (
    tester,
  ) async {
    final app = await pumpApp(tester, settings: dhaka);
    await openTab(tester, 'Settings');
    await tester.tap(find.text('Adjust minutes'));
    await tester.pumpAndSettle();
    final later = find.byTooltip('Fajr one minute later');
    await tester.tap(later);
    await tester.pump();
    await save(tester);

    await tester.tap(later);
    await tester.pump();

    expect(app.state.settings!.adjustments[PrayerSlot.fajr], 1);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('Save your changes?'), findsOneWidget);
  });

  testWidgets('a bad latitude is refused even when scrolled away', (
    tester,
  ) async {
    const custom = AppSettings(
      locationName: 'Custom location',
      latitude: 23.7,
      longitude: 90.4,
      timeZone: 'Asia/Dhaka',
    );
    final app = await pumpApp(tester, settings: custom);
    // A phone's screen, so that the top of the page can leave it.
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.75;
    await tester.pumpAndSettle();
    await openTab(tester, 'Settings');
    final page = find.byType(Scrollable).first;
    Future<void> scrollTo(Finder what, double step) =>
        tester.scrollUntilVisible(what, step, scrollable: page);

    await scrollTo(find.text('Adjust minutes'), 200);
    await tester.tap(find.text('Adjust minutes'));
    await tester.pumpAndSettle();
    await scrollTo(find.bySemanticsLabel('Latitude'), -200);
    await tester.enterText(find.bySemanticsLabel('Latitude'), '75');
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    await scrollTo(find.text('Never exported'), 300);
    expect(find.bySemanticsLabel('Latitude'), findsNothing);

    await tester.ensureVisible(find.widgetWithText(FilledButton, 'Save'));
    await tester.pumpAndSettle();
    await save(tester);

    expect(app.state.settings!.latitude, 23.7);
    expect(find.text('Check the latitude and longitude'), findsOneWidget);
  });

  Future<void> testAdhan(WidgetTester tester) async {
    await tester.tap(find.text('Test adhan in 2 minutes'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
  }

  testWidgets('the test says when adhan is off', (tester) async {
    await pumpApp(tester, settings: dhaka);
    await openTab(tester, 'Settings');
    await tester.tap(find.text('Play adhan'));
    await tester.pumpAndSettle();

    await testAdhan(tester);

    expect(
      find.textContaining('Adhan is off, so only a silent message'),
      findsOneWidget,
    );
  });

  testWidgets('and when notifications are blocked', (tester) async {
    final gateway = FakeGateway()
      ..current = const NotificationAccess(
        notifications: false,
        exactAlarms: true,
        batteryExempt: true,
      );
    await pumpApp(tester, settings: dhaka, gateway: gateway);
    await openTab(tester, 'Settings');

    await testAdhan(tester);

    expect(find.textContaining('Notifications are blocked'), findsOneWidget);
    expect(gateway.pending.keys, isNot(contains(testNotificationId)));
  });

  testWidgets('a wrong district is said however the page is scrolled', (
    tester,
  ) async {
    await pumpApp(tester, settings: dhaka);
    await openTab(tester, 'Settings');
    await tester.enterText(find.byType(TextField).first, 'Atlantis');
    await tester.pumpAndSettle();
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();

    await save(tester);

    expect(find.text('Check the district'), findsOneWidget);
  });

  testWidgets('the test says when an alarm could not be set', (tester) async {
    final gateway = FakeGateway()..failOn = (n) => n.id == testNotificationId;
    await pumpApp(tester, settings: dhaka, gateway: gateway);
    await openTab(tester, 'Settings');

    await testAdhan(tester);

    expect(find.textContaining('Not every alarm could be set'), findsOneWidget);
    expect(find.textContaining('Test adhan at'), findsNothing);
  });
}
