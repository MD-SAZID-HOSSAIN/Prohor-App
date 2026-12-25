import 'package:flutter/foundation.dart';

import '../data/models.dart';
import '../data/settings.dart';
import 'notification_gateway.dart';
import 'notification_plan.dart';

/// Keeps the phone's pending notifications in step with the settings and the
/// database, and remembers what the screen needs to warn about.
class AdhanScheduler extends ChangeNotifier {
  AdhanScheduler({
    required this.gateway,
    required this.store,
    required this.loadReminders,
    this.now = DateTime.now,
  });

  final NotificationGateway gateway;
  final SettingsStore store;
  final Future<List<Reminder>> Function() loadReminders;
  final DateTime Function() now;

  Future<void> _queue = Future.value();

  /// Null until the first check.
  NotificationAccess? access;

  /// The last rebuild could not schedule everything.
  bool failed = false;

  /// The date of the last adhan that is scheduled.
  DateTime? get scheduledUntil => store.scheduledUntil;

  /// Cancels what is pending and schedules it all again. Calls run one after
  /// another, so two at once cannot interleave.
  Future<void> rebuild() => _queue = _queue.then((_) => _rebuild());

  /// Rings in two minutes, to check that adhan plays with the app closed.
  Future<DateTime> scheduleTest() async {
    final due = now().add(const Duration(minutes: 2));
    await store.saveTestAt(due);
    await rebuild();
    return due;
  }

  /// Notifications first, because adhan needs them; then battery.
  Future<void> requestPermissions() async {
    final before = await gateway.access();
    if (!before.notifications) await gateway.requestNotifications();
    if (!before.batteryExempt) await gateway.requestBatteryExemption();
    await rebuild();
  }

  Future<void> _rebuild() async {
    try {
      final allowed = await gateway.access();
      access = allowed;
      final settings = store.load();
      if (settings != null) {
        final planned = planNotifications(
          settings: settings,
          reminders: await loadReminders(),
          now: now(),
          testAt: store.testAt,
        );
        await gateway.cancelPending();
        var complete = true;
        DateTime? last;
        for (final notification in planned) {
          // The plugin refuses a one-off time that has just passed.
          if (notification.repeat == ReminderRepeat.none &&
              !notification.at.isAfter(now())) {
            continue;
          }
          // One that cannot be set must not stop the rest.
          try {
            await gateway.schedule(notification, exact: allowed.exactAlarms);
          } catch (error, stack) {
            debugPrint('Could not schedule ${notification.id}: $error\n$stack');
            complete = false;
            continue;
          }
          if (notification.kind == NotificationKind.adhan ||
              notification.kind == NotificationKind.silentPrayer) {
            final at = notification.at;
            last = DateTime(at.year, at.month, at.day);
          }
        }
        await store.saveScheduledUntil(last);
        failed = !complete;
      } else {
        failed = false;
      }
    } catch (error, stack) {
      debugPrint('Scheduling failed: $error\n$stack');
      failed = true;
      await store.saveScheduledUntil(null);
    }
    notifyListeners();
  }
}
