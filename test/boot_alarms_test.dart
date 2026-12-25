import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'java_check.dart';

/// The Java rule that runs when the phone starts, before any Dart does.
const rule = '$javaDir/StaleAlarms.java';
const manifest = 'android/app/src/main/AndroidManifest.xml';

/// Runs the rule once for each case: channel, repeats, time, zone, minutes
/// from that time to now.
Future<List<bool>> stale(
  List<(String, bool, String, String, int)> cases,
) async {
  final java = await JavaCheck.compile(
    ['StaleAlarms'],
    '''
import com.sazid.prayer_app.StaleAlarms;
import java.time.LocalDateTime;
import java.time.ZoneId;

public class Check {
  public static void main(String[] a) {
    for (int i = 0; i < a.length; i += 5) {
      long now = LocalDateTime.parse(a[i + 2]).atZone(ZoneId.of(a[i + 3]))
          .toInstant().toEpochMilli() + Long.parseLong(a[i + 4]) * 60000;
      System.out.println(StaleAlarms.isStale(
          a[i], Boolean.parseBoolean(a[i + 1]), a[i + 2], a[i + 3], now));
    }
  }
}
''',
  );
  final printed = await java.run([
    for (final (channel, repeats, time, zone, later) in cases) ...[
      channel,
      '$repeats',
      time,
      zone,
      '$later',
    ],
  ]);
  return [for (final line in printed) line == 'true'];
}

void main() {
  test(
    'only a missed prayer is too old to ring after a restart',
    skip: noJdk,
    () async {
      const fajr = '2026-12-25T05:17:00';
      const zone = 'Asia/Dhaka';

      expect(
        await stale([
          // Hours late, adhan on or off.
          ('adhan_v2', false, fajr, zone, 285),
          ('prayer_silent_v1', false, fajr, zone, 11),
          // A few minutes late is still worth hearing, and so is what is due.
          ('adhan_v2', false, fajr, zone, 9),
          ('adhan_v2', false, fajr, zone, -60),
          // A missed reminder should still show, and a repeating one go on.
          ('reminders_v2', false, fajr, zone, 285),
          ('adhan_v2', true, fajr, zone, 285),
        ]),
        [true, true, false, false, false, false],
      );
    },
  );

  test('the start-up receiver is the one that drops them', () {
    final text = File(manifest).readAsStringSync();

    expect(text, contains('android:name=".BootReceiver"'));
    expect(
      text,
      isNot(
        contains(
          'flutterlocalnotifications.ScheduledNotificationBootReceiver"',
        ),
      ),
    );
    expect(text, contains('android.intent.action.BOOT_COMPLETED'));
  });

  test('the rule knows the prayer channels the app uses', () {
    final gateway = File('lib/services/local_notification_gateway.dart')
        .readAsStringSync();
    final used = [
      for (final match in RegExp(
        r"AndroidNotificationChannel\(\s*'((?:adhan|prayer)[^']*)'",
      ).allMatches(gateway))
        match[1]!,
    ];

    expect(used, hasLength(2));
    for (final channel in used) {
      expect(File(rule).readAsStringSync(), contains('"$channel"'));
    }
  });

  test('exact alarms are asked for on Android 12 too', () {
    // Android 12 and 12L have no USE_EXACT_ALARM.
    expect(
      File(manifest).readAsStringSync(),
      matches(
        RegExp(
          r'android\.permission\.SCHEDULE_EXACT_ALARM"\s+android:maxSdkVersion="32"',
        ),
      ),
    );
  });
}
