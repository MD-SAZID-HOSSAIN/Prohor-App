import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:permission_handler/permission_handler.dart';

import '../data/models.dart';
import 'notification_gateway.dart';
import 'notification_plan.dart';

/// A channel's sound cannot be changed once Android has created it. If a
/// sound file or its settings change, use a new ID and list the old one in
/// [_retiredChannels].
const _adhanChannel = AndroidNotificationChannel(
  'adhan_v2',
  'Adhan',
  description: 'Plays the adhan at each prayer time',
  importance: Importance.max,
  sound: RawResourceAndroidNotificationSound('azan'),
  audioAttributesUsage: AudioAttributesUsage.alarm,
);

const _silentChannel = AndroidNotificationChannel(
  'prayer_silent_v1',
  'Prayer message (silent)',
  description: 'Shown at prayer times when adhan is off',
  playSound: false,
);

const _reminderChannel = AndroidNotificationChannel(
  'reminders_v2',
  'Reminders',
  description: 'Your own reminders',
  importance: Importance.high,
  sound: RawResourceAndroidNotificationSound('reminder_tone'),
);

/// Channels with earlier sounds, removed so that Android does not list them.
const _retiredChannels = ['adhan_v1', 'reminders_v1'];

/// Talks to Android through flutter_local_notifications.
class LocalNotificationGateway implements NotificationGateway {
  LocalNotificationGateway._(this._plugin, this._android);

  final FlutterLocalNotificationsPlugin _plugin;
  final AndroidFlutterLocalNotificationsPlugin _android;

  static Future<LocalNotificationGateway> open() async {
    final plugin = FlutterLocalNotificationsPlugin();
    // The icon and the adhan file are listed in res/raw/keep.xml, or the
    // release build would remove them.
    await plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_notification'),
      ),
    );
    final android = plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()!;
    for (final channel in [_adhanChannel, _silentChannel, _reminderChannel]) {
      await android.createNotificationChannel(channel);
    }
    for (final id in _retiredChannels) {
      await android.deleteNotificationChannel(channelId: id);
    }
    return LocalNotificationGateway._(plugin, android);
  }

  @override
  Future<NotificationAccess> access() async => NotificationAccess(
    notifications: await _android.areNotificationsEnabled() ?? false,
    exactAlarms: await _android.canScheduleExactNotifications() ?? false,
    batteryExempt: await Permission.ignoreBatteryOptimizations.isGranted,
  );

  @override
  Future<void> cancelPending() => _plugin.cancelAllPendingNotifications();

  @override
  Future<void> schedule(
    PlannedNotification notification, {
    required bool exact,
  }) => _plugin.zonedSchedule(
    id: notification.id,
    title: notification.title,
    body: notification.body,
    scheduledDate: notification.at,
    notificationDetails: NotificationDetails(
      android: _details(notification.kind),
    ),
    androidScheduleMode: exact
        ? AndroidScheduleMode.exactAllowWhileIdle
        : AndroidScheduleMode.inexactAllowWhileIdle,
    matchDateTimeComponents: switch (notification.repeat) {
      ReminderRepeat.none => null,
      ReminderRepeat.daily => DateTimeComponents.time,
      ReminderRepeat.weekly => DateTimeComponents.dayOfWeekAndTime,
    },
  );

  @override
  Future<void> requestNotifications() async {
    final granted = await _android.requestNotificationsPermission();
    // Android stops showing its prompt after two refusals.
    if (granted != true) await _android.openAppNotificationSettings();
  }

  @override
  Future<void> requestExactAlarms() => _android.requestExactAlarmsPermission();

  @override
  Future<void> requestBatteryExemption() =>
      Permission.ignoreBatteryOptimizations.request();

  AndroidNotificationDetails _details(NotificationKind kind) {
    final channel = switch (kind) {
      NotificationKind.adhan => _adhanChannel,
      NotificationKind.silentPrayer => _silentChannel,
      NotificationKind.reminder || NotificationKind.renew => _reminderChannel,
    };
    final isReminder =
        kind == NotificationKind.reminder || kind == NotificationKind.renew;
    return AndroidNotificationDetails(
      channel.id,
      channel.name,
      channelDescription: channel.description,
      importance: channel.importance,
      priority: kind == NotificationKind.silentPrayer
          ? Priority.defaultPriority
          : Priority.high,
      playSound: channel.playSound,
      sound: channel.sound,
      audioAttributesUsage: channel.audioAttributesUsage,
      category: isReminder
          ? AndroidNotificationCategory.reminder
          : AndroidNotificationCategory.alarm,
      // Reminder titles can be personal, so the lock screen hides them.
      visibility: isReminder
          ? NotificationVisibility.private
          : NotificationVisibility.public,
    );
  }
}
