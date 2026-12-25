import 'package:flutter_test/flutter_test.dart';
import 'package:prayer_app/data/districts.dart';

void main() {
  test('there are 64 districts with unique names, in order', () {
    final names = [for (final d in districts) d.name];

    expect(names, hasLength(64));
    expect(names.toSet(), hasLength(64));
    expect(names, [...names]..sort());
  });

  test('every coordinate is inside Bangladesh', () {
    for (final d in districts) {
      expect(d.latitude, inInclusiveRange(20.5, 26.7), reason: d.name);
      expect(d.longitude, inInclusiveRange(88.0, 92.7), reason: d.name);
    }
  });
}
