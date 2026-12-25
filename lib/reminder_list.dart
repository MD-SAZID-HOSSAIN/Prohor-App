import 'package:flutter/foundation.dart';

import 'data/models.dart';
import 'data/reminder_repository.dart';

/// The time to store for a new or edited reminder. A repeating one starts at
/// its next occurrence, because Android ignores any later start date: [date]
/// counts only for a one-time reminder, and [weekday] only for a weekly one.
DateTime remindAtFor({
  required ReminderRepeat repeat,
  required DateTime date,
  required int hour,
  required int minute,
  required int weekday,
  required DateTime now,
}) {
  if (repeat == ReminderRepeat.none) {
    return DateTime(date.year, date.month, date.day, hour, minute);
  }
  var at = DateTime(now.year, now.month, now.day, hour, minute);
  while (!at.isAfter(now) ||
      (repeat == ReminderRepeat.weekly && at.weekday != weekday)) {
    at = DateTime(at.year, at.month, at.day + 1, hour, minute);
  }
  return at;
}

/// The reminders, shared by the screens. Every change is saved and read back.
class ReminderList extends ChangeNotifier {
  ReminderList(this._repo);

  final ReminderRepository _repo;
  List<Reminder>? _reminders;

  /// Called after a change, so that the alarms can be scheduled again.
  void Function()? onSaved;

  /// Null until loaded.
  List<Reminder>? get reminders => _reminders;

  Future<void> load() async {
    _reminders = await _repo.all();
    notifyListeners();
  }

  Future<void> add({
    required String title,
    required DateTime remindAt,
    required ReminderRepeat repeat,
  }) async {
    final trimmed = title.trim();
    if (trimmed.isEmpty) return;
    await _repo.add(title: trimmed, remindAt: remindAt, repeat: repeat);
    await changedElsewhere();
  }

  Future<void> update(
    int id, {
    required String title,
    required DateTime remindAt,
    required ReminderRepeat repeat,
  }) async {
    final trimmed = title.trim();
    if (trimmed.isEmpty) return;
    await _repo.update(id, title: trimmed, remindAt: remindAt, repeat: repeat);
    await changedElsewhere();
  }

  Future<void> delete(int id) async {
    await _repo.delete(id);
    await changedElsewhere();
  }

  /// Reads the reminders again and schedules them. Also used after an import.
  Future<void> changedElsewhere() async {
    await load();
    onSaved?.call();
  }
}
