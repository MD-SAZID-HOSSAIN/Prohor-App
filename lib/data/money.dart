import 'package:intl/intl.dart';

/// The largest price or quantity accepted, in hundredths: one crore. It keeps
/// price times quantity well inside an integer.
const _maxHundredths = 1000000000;

/// Reads a typed amount or quantity as whole hundredths, so that money is never
/// held as a fraction. Null unless it is above zero with at most two decimals.
int? parseHundredths(String text) {
  final match = RegExp(r'^(\d{0,9})(?:\.(\d{0,2}))?$')
      .firstMatch(text.trim().replaceAll(',', ''));
  if (match == null) return null;
  final whole = match[1]!;
  final value =
      int.parse(whole.isEmpty ? '0' : whole) * 100 +
      int.parse((match[2] ?? '').padRight(2, '0'));
  return value > 0 && value <= _maxHundredths ? value : null;
}

/// Price times quantity, rounded to the nearest paisa.
int totalPaisa(int pricePaisa, int quantityHundredths) =>
    (pricePaisa * quantityHundredths + 50) ~/ 100;

/// For example '৳1,00,000' or '৳12.50'.
String formatTaka(int paisa) {
  final taka = NumberFormat('#,##,##0', 'en_IN').format(paisa ~/ 100);
  final rest = paisa % 100;
  return rest == 0 ? '৳$taka' : '৳$taka.${'$rest'.padLeft(2, '0')}';
}

/// '4', '0.5' or '1.25'. Also used to put an amount back into a text field.
String formatQuantity(int hundredths) {
  final whole = hundredths ~/ 100;
  final rest = hundredths % 100;
  if (rest == 0) return '$whole';
  return rest % 10 == 0
      ? '$whole.${rest ~/ 10}'
      : '$whole.${'$rest'.padLeft(2, '0')}';
}

/// Seven digits before the point: the most that stays within one crore.
const _maxWholeDigits = 7;

/// The amount after one key of the app's keypad: a digit, '.', or '<' to
/// erase. Keys that would make something unreadable are ignored.
String typeAmount(String current, String key) {
  if (key == '<') {
    return current.isEmpty ? '' : current.substring(0, current.length - 1);
  }
  final point = current.indexOf('.');
  if (key == '.') {
    if (point >= 0) return current;
    return current.isEmpty ? '0.' : '$current.';
  }
  if (point >= 0) {
    return current.length - point > 2 ? current : '$current$key';
  }
  if (current == '0') return key;
  return current.length >= _maxWholeDigits ? current : '$current$key';
}

/// A half-typed amount with lakh grouping, such as '৳12,450.' or '৳0'.
String showTyped(String typed) {
  final point = typed.indexOf('.');
  final whole = point < 0 ? typed : typed.substring(0, point);
  final grouped = formatTaka((int.tryParse(whole) ?? 0) * 100);
  return point < 0 ? grouped : '$grouped${typed.substring(point)}';
}
