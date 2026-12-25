import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The release build drops any resource that is not listed in keep.xml, and a
/// missing sound file only shows on the phone. So both are checked here.
void main() {
  final gateway = File('lib/services/local_notification_gateway.dart')
      .readAsStringSync();
  final keep = File('android/app/src/main/res/raw/keep.xml').readAsStringSync();

  test('every sound a channel names is in the app and is kept', () {
    final names = [
      for (final m in RegExp(
        r"RawResourceAndroidNotificationSound\('(\w+)'\)",
      ).allMatches(gateway))
        m[1]!,
    ];

    expect(names, ['azan', 'reminder_tone']);
    for (final name in names) {
      expect(
        File('android/app/src/main/res/raw/$name.mp3').existsSync(),
        isTrue,
        reason: name,
      );
      expect(keep, contains('@raw/$name'));
    }
  });

  test('new sounds use new channels, and the old ones are removed', () {
    // Android never changes the sound of a channel that already exists.
    expect(gateway, contains("'adhan_v2'"));
    expect(gateway, contains("'reminders_v2'"));
    expect(gateway, contains("['adhan_v1', 'reminders_v1']"));
  });
}
