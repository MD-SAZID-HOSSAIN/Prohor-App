import 'notification_plan.dart';

/// What Android currently allows.
class NotificationAccess {
  const NotificationAccess({
    required this.notifications,
    required this.exactAlarms,
    required this.batteryExempt,
  });

  final bool notifications;
  final bool exactAlarms;
  final bool batteryExempt;
}

/// The part of the phone the scheduler talks to. Tests use a fake one.
abstract interface class NotificationGateway {
  Future<NotificationAccess> access();

  /// Removes what has not fired yet. A notification that is showing (and
  /// maybe still playing adhan) is left alone.
  Future<void> cancelPending();

  Future<void> schedule(
    PlannedNotification notification, {
    required bool exact,
  });

  Future<void> requestNotifications();
  Future<void> requestExactAlarms();
  Future<void> requestBatteryExemption();
}
