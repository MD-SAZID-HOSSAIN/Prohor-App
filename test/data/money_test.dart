import 'package:flutter_test/flutter_test.dart';
import 'package:prayer_app/data/money.dart';

void main() {
  test('typed amounts are read as hundredths', () {
    expect(parseHundredths('180'), 18000);
    expect(parseHundredths(' 12.5 '), 1250);
    expect(parseHundredths('0.25'), 25);
    expect(parseHundredths('.5'), 50);
    expect(parseHundredths('1,200'), 120000);
  });

  test('anything that is not an amount above zero is refused', () {
    for (final text in [
      '',
      '0',
      '-5',
      'ten',
      '1.234',
      '1..2',
      '100000000000',
    ]) {
      expect(parseHundredths(text), isNull, reason: text);
    }
  });

  test('the total is price times quantity, to the nearest paisa', () {
    expect(totalPaisa(1200, 400), 4800);
    expect(totalPaisa(8000, 50), 4000);
    expect(totalPaisa(333, 33), 110);
  });

  test('taka are written with lakh grouping and paisa only if any', () {
    expect(formatTaka(0), '৳0');
    expect(formatTaka(18000), '৳180');
    expect(formatTaka(1245000), '৳12,450');
    expect(formatTaka(10000000), '৳1,00,000');
    expect(formatTaka(1250), '৳12.50');
  });

  test('quantities are written without needless zeros', () {
    expect(formatQuantity(400), '4');
    expect(formatQuantity(50), '0.5');
    expect(formatQuantity(125), '1.25');
  });
}
