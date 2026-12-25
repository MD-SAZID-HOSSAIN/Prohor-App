import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:prayer_app/widgets/category_style.dart';

Future<void> tapAndSettle(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Finder button(String label) => find.widgetWithText(FilledButton, label);
Finder next() => find.widgetWithText(OutlinedButton, 'Save and add next');
Finder chip(String label) => find.widgetWithText(ChoiceChip, label);

/// Saves the expense; the button also says the amount.
Finder save() => find.byKey(const Key('save'));

/// The button under a list that opens the form.
Finder addExpenseButton() => find.byKey(const Key('add-expense'));

/// Text inside the part of the screen with this key.
Finder shows(String key, String text) =>
    find.descendant(of: find.byKey(Key(key)), matching: find.text(text));

/// Types an amount on the app's own keypad.
Future<void> enter(WidgetTester tester, String amount) async {
  for (final key in amount.split('')) {
    await tester.tap(find.byKey(Key('key-$key')));
    await tester.pump();
  }
}

/// The amount shown above the categories.
String shownAmount(WidgetTester tester) =>
    tester.widget<Text>(find.byKey(const Key('amount'))).data!;

Future<void> pick(WidgetTester tester, String category) =>
    tapAndSettle(tester, find.byKey(Key('pick-$category')));

bool picked(WidgetTester tester, String category) =>
    tester.widget<CategoryButton>(find.byKey(Key('pick-$category'))).selected;

/// What one of the small buttons (date, qty, note, event) says.
Finder extra(String key, String label) => shows(key, label);

/// Opens one of the small buttons.
Future<void> openExtra(WidgetTester tester, String key) =>
    tapAndSettle(tester, find.byKey(Key(key)));

Future<void> setNote(WidgetTester tester, String note) async {
  await openExtra(tester, 'note');
  await tester.enterText(find.byKey(const Key('item')), note);
  await tapAndSettle(tester, button('Done'));
}
