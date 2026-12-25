import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:prayer_app/app_state.dart';
import 'package:prayer_app/data/settings.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;

import 'data/test_prefs.dart';
import 'home_screen_test.dart' show dhakaTime;
import 'pump_app.dart';
import 'services/next_prayer_test.dart' show dhaka;

void main() {
  setUpAll(tz_data.initializeTimeZones);

  Brightness shown(WidgetTester tester) =>
      Theme.of(tester.element(find.byType(Scaffold).last)).brightness;

  void phoneIs(WidgetTester tester, Brightness brightness) {
    tester.platformDispatcher.platformBrightnessTestValue = brightness;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
  }

  Future<TestApp> openSettings(WidgetTester tester) async {
    final app = await pumpApp(
      tester,
      settings: dhaka,
      now: () => dhakaTime(10),
    );
    await openTab(tester, 'Settings');
    return app;
  }

  Future<void> choose(WidgetTester tester, String label) async {
    await tester.tap(
      find.descendant(
        of: find.byType(SegmentedButton<ThemeMode>),
        matching: find.text(label),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('dark can be chosen on a light phone, at once', (tester) async {
    phoneIs(tester, Brightness.light);
    final app = await openSettings(tester);
    expect(shown(tester), Brightness.light);

    await choose(tester, 'Dark');

    expect(shown(tester), Brightness.dark);
    expect(app.state.themeMode.value, ThemeMode.dark);
  });

  testWidgets('light can be chosen on a dark phone', (tester) async {
    phoneIs(tester, Brightness.dark);
    await openSettings(tester);

    await choose(tester, 'Light');

    expect(shown(tester), Brightness.light);
  });

  testWidgets('"Phone" goes back to following the phone', (tester) async {
    phoneIs(tester, Brightness.dark);
    await openSettings(tester);
    await choose(tester, 'Light');

    await choose(tester, 'Phone');

    expect(shown(tester), Brightness.dark);
  });

  test('the choice is remembered', () async {
    final state = AppState(await openTestStore());
    expect(state.themeMode.value, ThemeMode.system);

    await state.setThemeMode(ThemeMode.dark);

    final again = AppState(await SettingsStore.open());
    expect(again.themeMode.value, ThemeMode.dark);
  });
}
