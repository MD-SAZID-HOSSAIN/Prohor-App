import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:prayer_app/services/prayer_times.dart';
import 'package:prayer_app/theme.dart';
import 'package:prayer_app/widgets/sky_hero.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;

import 'home_screen_test.dart' show dhakaTime;
import 'pump_app.dart';
import 'services/next_prayer_test.dart' show dhaka;

/// How easy [a] is to read on [b], as accessibility guidelines measure it.
double contrast(Color a, Color b) {
  final x = a.computeLuminance(), y = b.computeLuminance();
  return (max(x, y) + 0.05) / (min(x, y) + 0.05);
}

void main() {
  setUpAll(tz_data.initializeTimeZones);

  DayTimes times() => computeDayTimes(DateTime(2026, 12, 25), dhaka);

  test('the sun moves from Fajr to Isha across five equal steps', () {
    final t = times();
    final prayers = [t.fajr, t.dhuhr, t.asr, t.maghrib, t.isha];

    expect(sunPosition(dhakaTime(3), prayers), 0);
    expect(sunPosition(t.dhuhr, prayers), 0.25);
    expect(sunPosition(t.maghrib, prayers), 0.75);
    expect(sunPosition(dhakaTime(23), prayers), 1);
    final between = t.dhuhr.add(t.asr.difference(t.dhuhr) ~/ 2);
    expect(sunPosition(between, prayers), closeTo(0.375, 0.001));
  });

  test('the sky follows the time of day', () {
    final t = times();

    expect(skyPhase(dhakaTime(3), t), SkyPhase.night);
    expect(skyPhase(dhakaTime(6), t), SkyPhase.dawn);
    expect(skyPhase(dhakaTime(13), t), SkyPhase.day);
    expect(skyPhase(dhakaTime(17), t), SkyPhase.dusk);
    expect(skyPhase(dhakaTime(20), t), SkyPhase.night);
  });

  test('text is easy to read in light and dark', () {
    for (final brightness in Brightness.values) {
      final colors = appTheme(brightness).colorScheme;
      for (final (text, ground) in [
        (colors.onSurface, colors.surface),
        (colors.onSurface, colors.surfaceContainerLow),
        (colors.onSurfaceVariant, colors.surfaceContainerLow),
        (colors.primary, colors.surfaceContainerLow),
        (colors.error, colors.surfaceContainerLow),
        (colors.onPrimary, colors.primary),
        (colors.onPrimaryContainer, colors.primaryContainer),
      ]) {
        expect(contrast(text, ground), greaterThan(4.5), reason: '$brightness');
      }
    }
    // White text on every sky.
    for (final phase in SkyPhase.values) {
      for (final color in skyColors(phase)) {
        expect(
          contrast(Colors.white, color),
          greaterThan(4.5),
          reason: '$phase',
        );
      }
    }
  });

  testWidgets('Home shows all five times at a glance', (tester) async {
    await pumpApp(tester, settings: dhaka, now: () => dhakaTime(10));

    final hero = find.byType(SkyHero);
    for (final label in ['Fajr', 'Dhuhr', 'Asr', 'Maghrib', 'Isha', '5:17']) {
      expect(
        find.descendant(of: hero, matching: find.text(label)),
        findsOneWidget,
        reason: label,
      );
    }
  });

  testWidgets('the app follows the phone into dark mode', (tester) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    await pumpApp(tester, settings: dhaka, now: () => dhakaTime(10));

    final context = tester.element(find.byType(NavigationBar));
    expect(Theme.of(context).brightness, Brightness.dark);
  });

  testWidgets('all five prayers fit on your phone without scrolling', (
    tester,
  ) async {
    await pumpApp(tester, settings: dhaka, now: () => dhakaTime(14));
    // A Redmi Note 10, with its status and navigation bars.
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.75;
    tester.view.padding = const FakeViewPadding(top: 80, bottom: 130);
    await tester.pumpAndSettle();

    final isha = find.widgetWithText(CheckboxListTile, 'Isha');
    expect(
      tester.getRect(isha).bottom,
      lessThanOrEqualTo(tester.getRect(find.byType(NavigationBar)).top),
    );
  });
}
