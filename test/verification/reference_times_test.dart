import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:prayer_app/data/settings.dart';
import 'package:prayer_app/services/prayer_times.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;

/// The Phase 2 gate: the app must be within 2 minutes of a trusted source.
///
/// Fill dhaka_reference.csv with 7 days from the Islamic Foundation's table or
/// your mosque: `date,fajr,dhuhr,asr,maghrib,isha` in 24-hour time.
const toleranceMinutes = 2;

const dhaka = AppSettings(
  locationName: 'Dhaka',
  latitude: 23.7115,
  longitude: 90.4111,
  timeZone: 'Asia/Dhaka',
  // What a new setup on the phone starts with.
  adjustments: islamicFoundationMargins,
);

void main() {
  setUpAll(tz_data.initializeTimeZones);

  final lines = File('test/verification/dhaka_reference.csv')
      .readAsLinesSync()
      .skip(1)
      .where((l) => l.trim().isNotEmpty && !l.startsWith('#'))
      .toList();

  test(
    'app times are within $toleranceMinutes minutes of the reference',
    skip: lines.isEmpty ? 'dhaka_reference.csv has no times yet' : false,
    () {
      final differences = <String>[];
      for (final line in lines) {
        final cells = [for (final c in line.split(',')) c.trim()];
        final day = DateTime.parse(cells[0]);
        final times = computeDayTimes(day, dhaka);
        final app = [
          ('fajr', times.fajr),
          ('dhuhr', times.dhuhr),
          ('asr', times.asr),
          ('maghrib', times.maghrib),
          ('isha', times.isha),
        ];
        for (var i = 0; i < app.length; i++) {
          final [hour, minute] = cells[i + 1]
              .split(':')
              .map(int.parse)
              .toList();
          final (name, time) = app[i];
          final diff = (time.hour * 60 + time.minute) - (hour * 60 + minute);
          if (diff.abs() > toleranceMinutes) {
            differences.add('${cells[0]} $name: app is $diff min off');
          }
        }
      }

      expect(differences, isEmpty);
    },
  );
}
