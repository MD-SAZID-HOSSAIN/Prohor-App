import 'dart:async';

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../backup_service.dart';
import '../prayer_marks.dart';
import '../reminder_list.dart';
import '../task_list.dart';

/// Export and import of the data, which Android does not back up for this app.
class BackupSection extends StatefulWidget {
  const BackupSection({super.key});

  @override
  State<BackupSection> createState() => _BackupSectionState();
}

class _BackupSectionState extends State<BackupSection> {
  Future<void> _export() => _attempt(() async {
    final saved = await context.read<Backup>().export();
    if (mounted) setState(() {});
    return saved ? 'Backup saved' : null;
  });

  Future<void> _import() => _attempt(() async {
    final backup = context.read<Backup>();
    final marks = context.read<PrayerMarks>();
    final tasks = context.read<TaskList>();
    final reminders = context.read<ReminderList>();

    final added = await backup.import();
    if (added == null) return null;
    // Every screen reads the database again; reminders are also rescheduled.
    marks.forget();
    await tasks.load();
    await reminders.changedElsewhere();
    return 'Imported ${added.days} days, ${added.tasks} tasks, '
        '${added.reminders} reminders';
  });

  /// Runs [action] and shows what it returns, or why it failed.
  Future<void> _attempt(Future<String?> Function() action) async {
    final messenger = ScaffoldMessenger.of(context);
    String? message;
    try {
      message = await action();
    } on FormatException catch (error) {
      debugPrint('Import refused: $error');
      message = 'That file is not a Prayer App backup. Nothing was changed.';
    } catch (error, stack) {
      debugPrint('Backup failed: $error\n$stack');
      message = 'Could not use that file.';
    }
    if (message != null) {
      messenger.showSnackBar(SnackBar(content: Text(message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final backup = context.read<Backup>();
    final last = backup.lastExport;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Backup', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 4),
        Text(
          last == null
              ? 'Never exported'
              : 'Last export: ${DateFormat('d MMM y').format(last)}',
        ),
        if (backup.isStale)
          Text(
            'Your last backup is more than 30 days old. Export again.',
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: [
            OutlinedButton.icon(
              icon: const Icon(Icons.upload),
              label: const Text('Export'),
              onPressed: () => unawaited(_export()),
            ),
            OutlinedButton.icon(
              icon: const Icon(Icons.download),
              label: const Text('Import'),
              onPressed: () => unawaited(_import()),
            ),
          ],
        ),
        const SizedBox(height: 8),
        const Text(
          'The file holds your prayer records, tasks and reminders. '
          'Keep a copy off this phone.',
        ),
      ],
    );
  }
}
