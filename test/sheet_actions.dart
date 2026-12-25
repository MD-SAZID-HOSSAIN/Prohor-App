import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:prayer_app/widgets/task_card.dart';

Future<void> tapAndSettle(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// Text inside the open task or reminder form.
Finder inSheet(String label) =>
    find.descendant(of: find.byType(BottomSheet), matching: find.text(label));

/// Text inside the confirmation window.
Finder inDialog(String label) =>
    find.descendant(of: find.byType(AlertDialog), matching: find.text(label));

/// Text inside the part of a screen with this key.
Finder inPart(String key, String text) =>
    find.descendant(of: find.byKey(Key(key)), matching: find.text(text));

Finder chip(String label) => find.widgetWithText(ChoiceChip, label);

Finder button(String label) => find.widgetWithText(FilledButton, label);

/// Buttons at the foot of a form may need scrolling into view.
Future<void> press(WidgetTester tester, String label) async {
  await tester.ensureVisible(find.text(label));
  await tester.pumpAndSettle();
  await tapAndSettle(tester, find.text(label));
}

Finder checkboxOf(String title) => find.descendant(
  of: find.ancestor(of: find.text(title), matching: find.byType(TaskCard)),
  matching: find.byType(Checkbox),
);

/// Opens the full form for a new task and types its title.
Future<void> startTask(WidgetTester tester, String title) async {
  await tapAndSettle(tester, find.byTooltip('More options'));
  await tester.enterText(find.byKey(const Key('task-title')), title);
  // Let the field bring its cursor into view before anything scrolls.
  await tester.pumpAndSettle();
}
