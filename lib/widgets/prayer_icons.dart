import 'package:material_ui/material_ui.dart';

import '../data/models.dart';

/// Each prayer by where the sun is at its time.
IconData prayerIcon(PrayerSlot slot) => switch (slot) {
  PrayerSlot.fajr => Icons.wb_twilight,
  PrayerSlot.dhuhr => Icons.wb_sunny,
  PrayerSlot.asr => Icons.wb_sunny_outlined,
  PrayerSlot.maghrib => Icons.wb_twilight,
  PrayerSlot.isha => Icons.nightlight_round,
  PrayerSlot.witr => Icons.nightlight_outlined,
};
