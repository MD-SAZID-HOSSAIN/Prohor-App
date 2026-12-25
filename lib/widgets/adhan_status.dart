import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../services/adhan_scheduler.dart';

/// Warnings when adhan cannot ring properly, and how far it is scheduled.
class AdhanStatus extends StatelessWidget {
  const AdhanStatus({super.key});

  @override
  Widget build(BuildContext context) {
    final scheduler = context.watch<AdhanScheduler>();
    final access = scheduler.access;
    final colors = Theme.of(context).colorScheme;
    final until = scheduler.scheduledUntil;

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
        if (until != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
            child: Text(
              'Adhan scheduled until ${DateFormat('d MMMM').format(until)}',
            ),
          ),
      ],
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
          final due = await context.read<AdhanScheduler>().scheduleTest();
          messenger.showSnackBar(
            SnackBar(
              content: Text(
                'Test adhan at ${DateFormat('h:mm a').format(due)}. '
                'You can close the app now.',
              ),
            ),
          );
        },
      ),
    );
  }
}
