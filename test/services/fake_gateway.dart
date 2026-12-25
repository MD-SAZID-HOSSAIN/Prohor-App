import 'package:prayer_app/services/notification_gateway.dart';
import 'package:prayer_app/services/notification_plan.dart';

/// Stands in for the phone's notification system.
class FakeGateway implements NotificationGateway {
  NotificationAccess current = const NotificationAccess(
    notifications: true,
    exactAlarms: true,
    batteryExempt: true,
  );

  /// Scheduled and not yet fired, keyed by ID as Android does it.
  final pending = <int, PlannedNotification>{};
  final exactFlags = <bool>{};
  final requests = <String>[];
  bool failToSchedule = false;

  /// Refuses the notifications this picks.
  bool Function(PlannedNotification)? failOn;

  /// Runs as the pending ones are cancelled, to let time pass there.
  void Function()? onCancel;

  @override
  Future<NotificationAccess> access() async => current;

  @override
  Future<void> cancelPending() async {
    onCancel?.call();
    pending.clear();
  }

  @override
  Future<void> schedule(
    PlannedNotification notification, {
    required bool exact,
  }) async {
    if (failToSchedule || (failOn?.call(notification) ?? false)) {
      throw StateError('no alarms today');
    }
    exactFlags.add(exact);
    pending[notification.id] = notification;
  }

  @override
  Future<void> requestNotifications() async => requests.add('notifications');

  @override
  Future<void> requestExactAlarms() async => requests.add('exact alarms');

  @override
  Future<void> requestBatteryExemption() async => requests.add('battery');
}
