import 'package:flutter_test/flutter_test.dart';
import 'package:prayer_app/data/money.dart';

void main() {
  String typed(String keys, [String start = '']) =>
      keys.split('').fold(start, typeAmount);

  test('keys build up an amount', () {
    expect(typed('180'), '180');
    expect(typed('12.5'), '12.5');
    expect(typed('.5'), '0.5');
  });

  test('a leading zero is replaced', () {
    expect(typed('05'), '5');
    expect(typed('00'), '0');
  });

  test('a second point and a third decimal are ignored', () {
    expect(typed('1.2.3'), '1.23');
    expect(typed('1.234'), '1.23');
  });

  test('it cannot grow past what can be saved', () {
    expect(typed('123456789012'), '1234567');
    expect(parseHundredths(typed('9999999999')), isNotNull);
  });

  test('erasing removes the last key', () {
    expect(typeAmount('180', '<'), '18');
    expect(typeAmount('', '<'), '');
  });

  test('a half-typed amount is shown with grouping', () {
    expect(showTyped(''), '৳0');
    expect(showTyped('12450'), '৳12,450');
    expect(showTyped('12.'), '৳12.');
    expect(showTyped('12.50'), '৳12.50');
  });
}
