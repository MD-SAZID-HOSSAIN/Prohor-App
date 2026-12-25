import 'package:flutter_test/flutter_test.dart';
import 'package:prayer_app/data/models.dart';
import 'package:prayer_app/data/prayer_log_repository.dart';
import 'package:prayer_app/prayer_marks.dart';
import 'package:sqflite/sqflite.dart';

import 'data/test_db.dart';

void main() {
  late Database db;
  late PrayerLogRepository log;
  final day = DateTime(2026, 12, 25);

  setUp(() async {
    db = await openTestDb();
    log = PrayerLogRepository(db);
  });
  tearDown(() => db.close());

  test('a day is read from the database when first asked for', () async {
    await log.setStatus(day, PrayerSlot.fajr, PrayerStatus.prayed);
    final marks = PrayerMarks(log);
    expect(marks.isLoaded(day), isFalse);

    await marks.load(day);

    expect(marks.isLoaded(day), isTrue);
    expect(marks.status(day, PrayerSlot.fajr), PrayerStatus.prayed);
    expect(marks.status(day, PrayerSlot.dhuhr), isNull);
  });

  test('a mark shows at once and is saved', () async {
    final marks = PrayerMarks(log);
    await marks.load(day);
    var changes = 0;
    marks.addListener(() => changes++);

    final saving = marks.set(day, PrayerSlot.asr, PrayerStatus.missed);
    expect(marks.status(day, PrayerSlot.asr), PrayerStatus.missed);
    expect(changes, 1);
    await saving;

    expect(await log.getDay(day), {PrayerSlot.asr: PrayerStatus.missed});
  });

  test('clearing a mark removes it', () async {
    await log.setStatus(day, PrayerSlot.isha, PrayerStatus.prayed);
    final marks = PrayerMarks(log);
    await marks.load(day);

    await marks.set(day, PrayerSlot.isha, null);

    expect(marks.status(day, PrayerSlot.isha), isNull);
    expect(await log.getDay(day), isEmpty);
  });

  test('a tap cycles not marked, prayed, missed', () {
    expect(nextStatus(null), PrayerStatus.prayed);
    expect(nextStatus(PrayerStatus.prayed), PrayerStatus.missed);
    expect(nextStatus(PrayerStatus.missed), isNull);
  });
}
