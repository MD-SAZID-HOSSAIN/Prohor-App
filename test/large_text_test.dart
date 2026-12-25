import 'dart:io';

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:prayer_app/data/event_repository.dart';
import 'package:prayer_app/data/reminder_repository.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import 'data/events_test.dart' show dec, trip;
import 'expense_actions.dart';
import 'home_screen_test.dart' show dhakaTime;
import 'pump_app.dart';
import 'services/next_prayer_test.dart' show dhaka;

/// The Android font, so that words are as wide as on a phone. The plain test
/// font makes every letter a square.
Future<void> _loadRoboto() async {
  final fonts =
      '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts';
  final loader = FontLoader('Roboto');
  for (final weight in ['Regular', 'Medium', 'Bold']) {
    loader.addFont(
      File('$fonts/Roboto-$weight.ttf')
          .readAsBytes()
          .then((bytes) => ByteData.view(bytes.buffer)),
    );
  }
  await loader.load();
}

/// Whether [finder]'s text is whole and on one line.
bool whole(WidgetTester tester, Finder finder) {
  final paragraph = tester.renderObject<RenderParagraph>(
    find.descendant(of: finder, matching: find.byType(RichText)).first,
  );
  final boxes = paragraph.getBoxesForSelection(
    TextSelection(
      baseOffset: 0,
      extentOffset: paragraph.text.toPlainText().length,
    ),
  );
  return !paragraph.didExceedMaxLines &&
      {for (final box in boxes) box.top.round()}.length == 1;
}

void main() {
  setUpAll(() async {
    tz_data.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation('Asia/Dhaka'));
    await _loadRoboto();
  });

  /// A Redmi Note 10 with about the largest font it offers.
  Future<void> large(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.75;
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpAndSettle();
  }

  testWidgets('prayer names and the tabs stay whole', (tester) async {
    await pumpApp(tester, settings: dhaka, now: () => dhakaTime(10));
    await large(tester);

    for (final name in ['Fajr', 'Dhuhr', 'Asr', 'Maghrib', 'Isha']) {
      // The first is the one in the sky at the top.
      expect(whole(tester, find.text(name).first), isTrue, reason: name);
    }
    final bar = find.byType(NavigationBar);
    for (final tab in ['Home', 'Prayers', 'Tasks', 'Reminders', 'Expenses']) {
      final label = find.descendant(of: bar, matching: find.text(tab));
      expect(whole(tester, label), isTrue, reason: tab);
    }
  });

  testWidgets('times on the day line stay whole', (tester) async {
    final db = await openWidgetTestDb();
    await ReminderRepository(db)
        .add(title: 'call', remindAt: DateTime(2026, 12, 25, 12, 30));
    await pumpApp(tester, settings: dhaka, db: db, now: () => dhakaTime(10));
    await openTab(tester, 'Reminders');
    await large(tester);

    for (final time in ['12:01', '10:00', '12:30']) {
      expect(whole(tester, find.text(time)), isTrue, reason: time);
    }
  });

  testWidgets('the add screen still names everything', (tester) async {
    final db = await openWidgetTestDb();
    await EventRepository(db).add(trip(dec(25), null, 'Trip'));
    await pumpApp(tester, settings: dhaka, db: db, now: () => dhakaTime(10));
    await openTab(tester, 'Expenses');
    await large(tester);
    await tapAndSettle(tester, addExpenseButton());

    for (final name in ['Transport', 'Shopping', 'Education', 'Charity']) {
      expect(whole(tester, find.text(name)), isTrue, reason: name);
    }
    expect(whole(tester, extra('event', 'Trip')), isTrue);
    expect(tester.getSize(extra('event', 'Trip')).width, greaterThan(30));
  });
}
