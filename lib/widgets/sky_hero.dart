import 'dart:math';

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../data/models.dart';
import '../services/prayer_times.dart';
import '../theme.dart';

enum SkyPhase { night, dawn, day, dusk }

/// Which sky it is at [now] on the day of [times].
SkyPhase skyPhase(DateTime now, DayTimes times) {
  if (now.isBefore(times.fajr) || !now.isBefore(times.isha)) {
    return SkyPhase.night;
  }
  if (now.isBefore(times.sunrise.add(const Duration(minutes: 30)))) {
    return SkyPhase.dawn;
  }
  return now.isBefore(times.asr) ? SkyPhase.day : SkyPhase.dusk;
}

/// Top and bottom of the sky. All dark enough for white text.
List<Color> skyColors(SkyPhase phase) => switch (phase) {
  SkyPhase.night => const [Color(0xFF121938), Color(0xFF2C3363)],
  SkyPhase.dawn => const [Color(0xFF3F3470), Color(0xFF9A4A55)],
  SkyPhase.day => const [Color(0xFF0E5C4A), Color(0xFF17667A)],
  SkyPhase.dusk => const [Color(0xFF4C3266), Color(0xFF9B472C)],
};

/// Where the sun stands among the five prayers, from 0 (Fajr) to 1 (Isha),
/// each prayer a quarter of the way after the one before.
double sunPosition(DateTime now, List<DateTime> prayers) {
  if (!now.isAfter(prayers.first)) return 0;
  for (var i = 1; i < prayers.length; i++) {
    if (now.isBefore(prayers[i])) {
      final from = prayers[i - 1];
      final part =
          now.difference(from).inSeconds /
          prayers[i].difference(from).inSeconds;
      return (i - 1 + part) / (prayers.length - 1);
    }
  }
  return 1;
}

/// The sky as it is now: the next prayer, the time left, and the day's five
/// prayers on the sun's path.
class SkyHero extends StatelessWidget {
  const SkyHero({
    super.key,
    required this.now,
    required this.times,
    required this.marks,
    required this.next,
    required this.nextIsTomorrow,
  });

  final DateTime now;
  final DayTimes times;

  /// Today's marks.
  final Map<PrayerSlot, PrayerStatus?> marks;
  final ({PrayerSlot slot, DateTime time}) next;
  final bool nextIsTomorrow;

  @override
  Widget build(BuildContext context) {
    final phase = skyPhase(now, times);
    final prayers = [for (final slot in dailyPrayers) times.of(slot)];
    final soft = Colors.white.withValues(alpha: 0.85);
    const figures = [FontFeature.tabularFigures()];

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 6),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: skyColors(phase),
        ),
      ),
      child: Column(
        children: [
          Text(
            'Next: ${prayerName(next.slot)}',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.w700,
            ),
          ),
          Text(
            '${nextIsTomorrow ? 'Tomorrow, ' : ''}'
            '${DateFormat('h:mm a').format(next.time)}',
            style: TextStyle(color: soft, fontSize: 15),
          ),
          const SizedBox(height: 4),
          Text(
            'in ${formatCountdown(next.time.difference(now))}',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 36,
              fontWeight: FontWeight.w300,
              fontFeatures: figures,
            ),
          ),
          SizedBox(
            height: 66,
            width: double.infinity,
            // The names and times below say the same in words.
            child: ExcludeSemantics(
              child: CustomPaint(
                painter: _SunPath(
                  position: sunPosition(now, prayers),
                  night: phase == SkyPhase.night,
                  statuses: [for (final slot in dailyPrayers) marks[slot]],
                  next: nextIsTomorrow ? null : dailyPrayers.indexOf(next.slot),
                ),
              ),
            ),
          ),
          Row(
            children: [
              for (final slot in dailyPrayers)
                Expanded(
                  child: Column(
                    children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          prayerName(slot),
                          style: TextStyle(
                            color: slot == next.slot && !nextIsTomorrow
                                ? AppColors.marigold
                                : Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Text(
                        DateFormat('h:mm').format(times.of(slot)),
                        style: TextStyle(
                          color: soft,
                          fontSize: 12,
                          fontFeatures: figures,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// An arc with a dot for each prayer, above its name, and the sun or moon.
class _SunPath extends CustomPainter {
  const _SunPath({
    required this.position,
    required this.night,
    required this.statuses,
    required this.next,
  });

  final double position;
  final bool night;
  final List<PrayerStatus?> statuses;
  final int? next;

  @override
  void paint(Canvas canvas, Size size) {
    final column = size.width / statuses.length;
    Offset at(double x) => Offset(
      x,
      size.height - 14 - sin(pi * x / size.width) * (size.height - 30),
    );

    final path = Path()..moveTo(0, at(0).dy);
    for (var x = 4.0; x <= size.width; x += 4) {
      path.lineTo(x, at(x).dy);
    }
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = Colors.white.withValues(alpha: 0.35),
    );

    for (var i = 0; i < statuses.length; i++) {
      final centre = at((i + 0.5) * column);
      final ring = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = i == next ? AppColors.marigold : Colors.white;
      // Covers the path behind the dot.
      canvas.drawCircle(centre, 8, Paint()..color = const Color(0x55000000));
      canvas.drawCircle(centre, 7, ring);
      switch (statuses[i]) {
        case PrayerStatus.prayed:
          canvas.drawCircle(centre, 7, Paint()..color = Colors.white);
          canvas.drawPath(
            Path()
              ..moveTo(centre.dx - 3.5, centre.dy)
              ..lineTo(centre.dx - 1, centre.dy + 3)
              ..lineTo(centre.dx + 4, centre.dy - 3),
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2
              ..strokeCap = StrokeCap.round
              ..color = const Color(0xFF0E5C4A),
          );
        case PrayerStatus.missed:
          final cross = Paint()
            ..strokeWidth = 2
            ..color = const Color(0xFFFFB4AB);
          canvas.drawCircle(centre, 7, cross..style = PaintingStyle.stroke);
          canvas.drawLine(
            centre.translate(-4, -4),
            centre.translate(4, 4),
            cross,
          );
        case null:
          break;
      }
    }

    // The sun, or the moon at night, sits just above the path.
    final sun = at((0.5 + position * (statuses.length - 1)) * column)
        .translate(0, -18);
    if (night) {
      final moon = Path.combine(
        PathOperation.difference,
        Path()..addOval(Rect.fromCircle(center: sun, radius: 8)),
        Path()
          ..addOval(Rect.fromCircle(center: sun.translate(4.5, -3), radius: 7)),
      );
      canvas.drawPath(moon, Paint()..color = const Color(0xFFF4F1D0));
    } else {
      canvas
        ..drawCircle(
          sun,
          11,
          Paint()..color = AppColors.marigold.withValues(alpha: 0.3),
        )
        ..drawCircle(sun, 7, Paint()..color = AppColors.marigold);
    }
  }

  @override
  bool shouldRepaint(_SunPath old) =>
      old.position != position ||
      old.night != night ||
      old.next != next ||
      !_same(old.statuses, statuses);

  static bool _same(List<PrayerStatus?> a, List<PrayerStatus?> b) {
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}
