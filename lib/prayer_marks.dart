import 'package:flutter/foundation.dart';

import 'data/dates.dart';
import 'data/models.dart';
import 'data/prayer_log_repository.dart';

/// What a tap turns a mark into: not marked, prayed, missed, and round again.
PrayerStatus? nextStatus(PrayerStatus? status) => switch (status) {
  null => PrayerStatus.prayed,
  PrayerStatus.prayed => PrayerStatus.missed,
  PrayerStatus.missed => null,
};

/// The prayer marks, shared by the screens so that they always agree.
class PrayerMarks extends ChangeNotifier {
  PrayerMarks(this._log);

  final PrayerLogRepository _log;
  final _days = <String, Map<PrayerSlot, PrayerStatus>>{};
  final _loading = <String, Future<void>>{};

  bool isLoaded(DateTime day) => _days.containsKey(dateKey(day));

  /// Null means not marked, or not loaded yet.
  PrayerStatus? status(DateTime day, PrayerSlot slot) =>
      _days[dateKey(day)]?[slot];

  /// Reads [day] from the database once. Safe to call while building.
  Future<void> load(DateTime day) {
    final key = dateKey(day);
    if (_days.containsKey(key)) return Future.value();
    return _loading[key] ??= _read(day, key);
  }

  Future<void> _read(DateTime day, String key) async {
    try {
      _days[key] = await _log.getDay(day);
      notifyListeners();
    } finally {
      _loading.remove(key);
    }
  }

  /// Every marked day up to [last], for the history.
  Future<Map<String, Map<PrayerSlot, PrayerStatus>>> upTo(DateTime last) =>
      _log.getRange(DateTime(2000), last);

  /// Drops what was read, after the database has been changed elsewhere.
  void forget() {
    _days.clear();
    notifyListeners();
  }

  /// Shows the mark at once and saves it. A null [status] clears it.
  Future<void> set(DateTime day, PrayerSlot slot, PrayerStatus? status) async {
    final key = dateKey(day);
    if (!_days.containsKey(key)) await load(day);
    final marks = _days[key]!;
    if (status == null) {
      marks.remove(slot);
    } else {
      marks[slot] = status;
    }
    notifyListeners();
    await _log.setStatus(day, slot, status);
  }
}
