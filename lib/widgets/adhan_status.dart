import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../services/adhan_scheduler.dart';

/// Warnings when adhan cannot ring properly.
class AdhanStatus extends StatelessWidget {
  const AdhanStatus({super.key});

  @override
  Widget build(BuildContext context) {
    final scheduler = context.watch<AdhanScheduler>();
    final access = scheduler.access;
    final colors = Theme.of(context).colorScheme;

    Widget warning(
      String message,
      String button,
      Future<void> Function() action, {
      bool serious = true,
    }) => Card(
      color: serious ? colors.errorContainer : colors.tertiaryContainer,
      child: ListTile(
        textColor: serious
            ? colors.onErrorContainer
            : colors.onTertiaryContainer,
        title: Text(message),
        trailing: TextButton(
          onPressed: () async {
            await action();
            await scheduler.rebuild();
          },
          child: Text(button),
        ),
      ),
    );

    final gateway = scheduler.gateway;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (access != null && !access.notifications)
          warning(
            'Adhan is off: notifications are not allowed.',
            'Allow',
            gateway.requestNotifications,
          ),
        if (access != null && !access.exactAlarms)
          warning(
            'Adhan may ring late: exact alarms are not allowed.',
            'Settings',
            gateway.requestExactAlarms,
          ),
        if (scheduler.failed)
          warning('Adhan could not be scheduled.', 'Try again', () async {}),
        if (access != null && !access.batteryExempt)
          warning(
            'Battery optimization can delay adhan.',
            'Allow',
            gateway.requestBatteryExemption,
            serious: false,
          ),
      ],
    );
  }
}

/// How far ahead adhan is scheduled.
class AdhanUntil extends StatelessWidget {
  const AdhanUntil({super.key});

  @override
  Widget build(BuildContext context) {
    final until = context.watch<AdhanScheduler>().scheduledUntil;
    if (until == null) return const SizedBox.shrink();
    final color = Theme.of(context).colorScheme.onSurfaceVariant;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.notifications_active_outlined, size: 16, color: color),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              'Adhan scheduled until ${DateFormat('d MMMM').format(until)}',
              style: TextStyle(color: color, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }
}

/// Rings the adhan in two minutes, to check that it plays with the app closed.
class TestAdhanButton extends StatelessWidget {
  const TestAdhanButton({super.key});

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: OutlinedButton.icon(
        icon: const Icon(Icons.notifications_active),
        label: const Text('Test adhan in 2 minutes'),
        onPressed: () async {
          final messenger = ScaffoldMessenger.of(context);
          final scheduler = context.read<AdhanScheduler>();
          final adhan = context.read<AppState>().settings?.adhanEnabled ?? true;
          void say(String message) =>
              messenger.showSnackBar(SnackBar(content: Text(message)));

          // Looked up again: it may have changed since the last look.
          if (!(await scheduler.gateway.access()).notifications) {
            say(
              'Notifications are blocked, so nothing can ring. Allow them on '
              'Home first.',
            );
            return;
          }
          final at = DateFormat('h:mm a')
              .format(await scheduler.scheduleTest());
          if (scheduler.failed) {
            say(
              'Not every alarm could be set, so the test may not ring. Try '
              'again.',
            );
            return;
          }
          say(
            adhan
                ? 'Test adhan at $at. You can close the app now.'
                : 'Adhan is off, so only a silent message will show at $at.',
          );
        },
      ),
    );
  }
}
