import 'package:adhan_dart/adhan_dart.dart';
import 'package:timezone/timezone.dart' as tz;

import '../data/models.dart';
import '../data/settings.dart';

/// The methods offered to the user. `other` has no angles, so it is left out.
final offeredMethods = [
  for (final method in CalculationMethod.values)
    if (method != CalculationMethod.other) method,
];

/// The five daily prayers, in order. Witr has no time of its own.
const dailyPrayers = [
  PrayerSlot.fajr,
  PrayerSlot.dhuhr,
  PrayerSlot.asr,
  PrayerSlot.maghrib,
  PrayerSlot.isha,
];

/// The prayers whose time the user can move by a few minutes.
const adjustableSlots = dailyPrayers;

/// 'Fajr', 'Dhuhr' and so on.
String prayerName(PrayerSlot slot) =>
    '${slot.name[0].toUpperCase()}${slot.name.substring(1)}';

/// '+2', '-3' or '0'.
String signedMinutes(int minutes) => minutes > 0 ? '+$minutes' : '$minutes';

/// For example 'Dhuhr +2, Maghrib +3 min'.
String describeAdjustments(Map<PrayerSlot, int> adjustments) {
  final parts = [
    for (final slot in adjustableSlots)
      if ((adjustments[slot] ?? 0) != 0)
        '${prayerName(slot)} ${signedMinutes(adjustments[slot]!)}',
  ];
  return parts.isEmpty ? 'No adjustment' : '${parts.join(', ')} min';
}

/// One day's times, in the saved time zone and rounded to the minute.
/// The screen and the notifications must both use these values.
class DayTimes {
  const DayTimes({
    required this.fajr,
    required this.sunrise,
    required this.dhuhr,
    required this.asr,
    required this.maghrib,
    required this.isha,
  });

  final tz.TZDateTime fajr;
  final tz.TZDateTime sunrise;
  final tz.TZDateTime dhuhr;
  final tz.TZDateTime asr;
  final tz.TZDateTime maghrib;
  final tz.TZDateTime isha;

  /// The start of one of the [dailyPrayers].
  tz.TZDateTime of(PrayerSlot slot) => switch (slot) {
    PrayerSlot.fajr => fajr,
    PrayerSlot.dhuhr => dhuhr,
    PrayerSlot.asr => asr,
    PrayerSlot.maghrib => maghrib,
    PrayerSlot.isha => isha,
    PrayerSlot.witr => throw ArgumentError.value(slot, 'slot', 'has no time'),
  };
}

/// Calculates the times for the calendar date of [day]. The clock time of
/// [day] is ignored. Needs the time zone database to be initialized.
DayTimes computeDayTimes(DateTime day, AppSettings settings) {
  int adjustment(PrayerSlot slot) => settings.adjustments[slot] ?? 0;

  final parameters = _parameters(settings.method)
    ..madhab = settings.madhab
    ..adjustments = {
      Prayer.fajr: adjustment(PrayerSlot.fajr),
      Prayer.dhuhr: adjustment(PrayerSlot.dhuhr),
      Prayer.asr: adjustment(PrayerSlot.asr),
      Prayer.maghrib: adjustment(PrayerSlot.maghrib),
      Prayer.isha: adjustment(PrayerSlot.isha),
    };
  // adhan_dart reads only the year, month and day, and returns UTC.
  final times = PrayerTimes(
    date: DateTime.utc(day.year, day.month, day.day),
    coordinates: Coordinates(settings.latitude, settings.longitude),
    calculationParameters: parameters,
  );

  final location = tz.getLocation(settings.timeZone);
  tz.TZDateTime local(DateTime utc) => tz.TZDateTime.from(utc, location);

  return DayTimes(
    fajr: local(times.fajr),
    sunrise: local(times.sunrise),
    dhuhr: local(times.dhuhr),
    asr: local(times.asr),
    maghrib: local(times.maghrib),
    isha: local(times.isha),
  );
}

CalculationParameters _parameters(CalculationMethod method) => switch (method) {
  CalculationMethod.algerian => CalculationMethodParameters.algerian(),
  CalculationMethod.dubai => CalculationMethodParameters.dubai(),
  CalculationMethod.egyptian => CalculationMethodParameters.egyptian(),
  CalculationMethod.france => CalculationMethodParameters.france(),
  CalculationMethod.gulfRegion => CalculationMethodParameters.gulfRegion(),
  CalculationMethod.indonesian => CalculationMethodParameters.indonesian(),
  CalculationMethod.jafari => CalculationMethodParameters.jafari(),
  CalculationMethod.jordan => CalculationMethodParameters.jordan(),
  CalculationMethod.karachi => CalculationMethodParameters.karachi(),
  CalculationMethod.kuwait => CalculationMethodParameters.kuwait(),
  CalculationMethod.moonsightingCommittee =>
    CalculationMethodParameters.moonsightingCommittee(),
  CalculationMethod.morocco => CalculationMethodParameters.morocco(),
  CalculationMethod.muslimWorldLeague =>
    CalculationMethodParameters.muslimWorldLeague(),
  CalculationMethod.northAmerica => CalculationMethodParameters.northAmerica(),
  CalculationMethod.other => CalculationMethodParameters.other(),
  CalculationMethod.portugal => CalculationMethodParameters.portugal(),
  CalculationMethod.qatar => CalculationMethodParameters.qatar(),
  CalculationMethod.russia => CalculationMethodParameters.russia(),
  CalculationMethod.singapore => CalculationMethodParameters.singapore(),
  CalculationMethod.tehran => CalculationMethodParameters.tehran(),
  CalculationMethod.tunisia => CalculationMethodParameters.tunisia(),
  CalculationMethod.turkiye => CalculationMethodParameters.turkiye(),
  CalculationMethod.ummAlQura => CalculationMethodParameters.ummAlQura(),
};

/// The calendar date of [now] in [timeZone].
DateTime calendarDay(DateTime now, String timeZone) {
  final local = tz.TZDateTime.from(now, tz.getLocation(timeZone));
  return DateTime(local.year, local.month, local.day);
}

/// The first prayer that starts after [now]: after Isha, the next day's Fajr.
({PrayerSlot slot, tz.TZDateTime time}) nextPrayer(
  DateTime now,
  AppSettings settings,
) {
  final today = calendarDay(now, settings.timeZone);
  final times = computeDayTimes(today, settings);
  for (final slot in dailyPrayers) {
    if (times.of(slot).isAfter(now)) return (slot: slot, time: times.of(slot));
  }
  final tomorrow = DateTime(today.year, today.month, today.day + 1);
  return (
    slot: PrayerSlot.fajr,
    time: computeDayTimes(tomorrow, settings).fajr,
  );
}

/// 'h:mm:ss'.
String formatCountdown(Duration left) {
  String two(int part) => '$part'.padLeft(2, '0');
  return '${left.inHours}:${two(left.inMinutes % 60)}:'
      '${two(left.inSeconds % 60)}';
}
