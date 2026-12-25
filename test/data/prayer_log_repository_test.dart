import 'package:flutter_test/flutter_test.dart';
import 'package:prayer_app/data/models.dart';
import 'package:prayer_app/data/prayer_log_repository.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'test_db.dart';

void main() {
  late Database db;
  late PrayerLogRepository repo;
  final day = DateTime(2026, 12, 24, 13, 30);

  setUp(() async {
    db = await openTestDb();
    repo = PrayerLogRepository(db);
  });
  tearDown(() => db.close());

  test('an unmarked day has no entries', () async {
    expect(await repo.getDay(day), isEmpty);
  });

  test('a mark cycles prayed, missed, not marked (1, 2, NULL)', () async {
    Future<Object?> stored() async =>
        (await db.query('prayer_log')).single['asr'];

    await repo.setStatus(day, PrayerSlot.asr, PrayerStatus.prayed);
    expect(await stored(), 1);

    await repo.setStatus(day, PrayerSlot.asr, PrayerStatus.missed);
    expect(await stored(), 2);

    await repo.setStatus(day, PrayerSlot.asr, null);
    expect(await stored(), isNull);
    expect(await repo.getDay(day), isEmpty);
  });

  test('marking one prayer leaves the others on that day alone', () async {
    await repo.setStatus(day, PrayerSlot.fajr, PrayerStatus.prayed);
    await repo.setStatus(day, PrayerSlot.isha, PrayerStatus.missed);

    expect(await repo.getDay(day), {
      PrayerSlot.fajr: PrayerStatus.prayed,
      PrayerSlot.isha: PrayerStatus.missed,
    });
    expect((await db.query('prayer_log')).single['date'], '2026-12-24');
  });

  test('getRange returns only marked days inside the range', () async {
    for (final d in [20, 21, 23, 25]) {
      await repo.setStatus(
        DateTime(2026, 12, d),
        PrayerSlot.fajr,
        PrayerStatus.prayed,
      );
    }

    final range = await repo.getRange(
      DateTime(2026, 12, 21),
      DateTime(2026, 12, 23),
    );

    expect(range.keys, ['2026-12-21', '2026-12-23']);
    expect(range['2026-12-21'], {PrayerSlot.fajr: PrayerStatus.prayed});
  });
}
