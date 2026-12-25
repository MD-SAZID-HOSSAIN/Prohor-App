import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';

const res = 'android/app/src/main/res';

/// The colour at a point of the icon's 108 x 108 drawing, in a legacy PNG,
/// which shows the middle 72 of it.
Future<({int width, int red, int green, int blue})> sample(
  String path,
  double x,
  double y,
) async {
  final codec = await ui.instantiateImageCodec(await File(path).readAsBytes());
  final image = (await codec.getNextFrame()).image;
  final data = (await image.toByteData())!;
  final px = ((x - 18) / 72 * image.width).round();
  final py = ((y - 18) / 72 * image.height).round();
  final at = (py * image.width + px) * 4;
  return (
    width: image.width,
    red: data.getUint8(at),
    green: data.getUint8(at + 1),
    blue: data.getUint8(at + 2),
  );
}

void main() {
  test('the icon has its own background, drawing and one-colour form', () {
    final file = File('$res/mipmap-anydpi-v26/ic_launcher.xml');
    expect(file.existsSync(), isTrue);
    final icon = file.readAsStringSync();

    for (final part in ['background', 'foreground', 'monochrome']) {
      expect(icon, contains('<$part android:drawable='));
      expect(
        File('$res/drawable/ic_launcher_$part.xml').existsSync(),
        isTrue,
        reason: part,
      );
    }
  });

  test('older phones get the same picture: a navy P on white', () async {
    const sizes = {
      'mdpi': 48,
      'hdpi': 72,
      'xhdpi': 96,
      'xxhdpi': 144,
      'xxxhdpi': 192,
    };
    for (final MapEntry(key: density, value: size) in sizes.entries) {
      final path = '$res/mipmap-$density/ic_launcher.png';
      // The stem of the P, and an empty spot above and to the right.
      final stem = await sample(path, 41, 60);
      final ground = await sample(path, 72, 72);

      expect(stem.width, size, reason: density);
      expect(stem.blue, inInclusiveRange(50, 100), reason: density);
      expect(stem.red, lessThan(50), reason: density);
      expect(ground.red, greaterThan(235), reason: density);
      expect(ground.blue, greaterThan(235), reason: density);
    }
  });
}
