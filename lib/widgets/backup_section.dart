import 'dart:async';

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../backup_service.dart';
import '../expense_list.dart';
import '../prayer_marks.dart';
import '../reminder_list.dart';
import '../services/backup_files.dart';
import '../task_list.dart';

/// Export and import of the data, which Android does not back up for this app.
class BackupSection extends StatefulWidget {
  const BackupSection({super.key});

  @override
  State<BackupSection> createState() => _BackupSectionState();
}

class _BackupSectionState extends State<BackupSection> {
  /// A file is being made or read. With a password that takes a few seconds.
  var _working = false;

  void _setWorking(bool working) {
    if (mounted) setState(() => _working = working);
  }

  Future<void> _export() => _attempt(() async {
    final backup = context.read<Backup>();
    final password = await showDialog<String>(
      context: context,
      builder: (_) => const _ExportDialog(),
    );
    if (password == null) return null;
    _setWorking(true);
    final saved = await backup.export(
      password: password.isEmpty ? null : password,
    );
    return saved ? 'Backup saved' : null;
  });

  Future<void> _import() => _attempt(() async {
    final backup = context.read<Backup>();
    final marks = context.read<PrayerMarks>();
    final tasks = context.read<TaskList>();
    final reminders = context.read<ReminderList>();
    final expenses = context.read<ExpenseList>();

    final added = await backup.import(
      askPassword: () async {
        if (!mounted) return null;
        final password = await showDialog<String>(
          context: context,
          builder: (_) => const _PasswordDialog(),
        );
        if (password != null) _setWorking(true);
        return password;
      },
    );
    if (added == null) return null;
    // Every screen reads the database again; reminders are also rescheduled.
    marks.forget();
    await tasks.load();
    await reminders.changedElsewhere();
    await expenses.load();
    return 'Imported ${added.days} days, ${added.tasks} tasks, '
        '${added.reminders} reminders, ${added.expenses} expenses, '
        '${added.events} events';
  });

  /// Runs [action] and shows what it returns, or why it failed.
  Future<void> _attempt(Future<String?> Function() action) async {
    final messenger = ScaffoldMessenger.of(context);
    String? message;
    try {
      message = await action();
    } on WrongPassword {
      message = 'Wrong password. Nothing was changed.';
    } on FormatException catch (error) {
      debugPrint('Import refused: $error');
      message = 'That file is not a Prohor backup. Nothing was changed.';
    } catch (error, stack) {
      debugPrint('Backup failed: $error\n$stack');
      message = 'Could not use that file.';
    } finally {
      // Also shows the new date of the last export.
      _setWorking(false);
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
              onPressed: _working ? null : () => unawaited(_export()),
            ),
            OutlinedButton.icon(
              icon: const Icon(Icons.download),
              label: const Text('Import'),
              onPressed: _working ? null : () => unawaited(_import()),
            ),
            if (_working)
              const SizedBox.square(
                dimension: 40,
                child: Padding(
                  padding: EdgeInsets.all(8),
                  child: CircularProgressIndicator(strokeWidth: 3),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        const Text(
          'The file holds your prayer records, tasks, reminders and expenses. '
          'Keep a copy off this phone, with a password to keep it private.',
        ),
      ],
    );
  }
}

/// Asks whether to lock the file. Returns the password, empty for none, or
/// nothing when cancelled.
class _ExportDialog extends StatefulWidget {
  const _ExportDialog();

  @override
  State<_ExportDialog> createState() => _ExportDialogState();
}

class _ExportDialogState extends State<_ExportDialog> {
  final _password = TextEditingController();
  final _again = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _password.dispose();
    _again.dispose();
    super.dispose();
  }

  void _done() {
    if (_password.text != _again.text) {
      setState(() => _error = 'The passwords differ');
      return;
    }
    Navigator.pop(context, _password.text);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: const Text('Export backup'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text(
          'A password keeps others from reading the file. A forgotten one '
          'cannot be recovered.',
        ),
        const SizedBox(height: 12),
        TextField(
          key: const Key('password'),
          controller: _password,
          obscureText: true,
          decoration: const InputDecoration(labelText: 'Password (optional)'),
        ),
        const SizedBox(height: 8),
        TextField(
          key: const Key('password-again'),
          controller: _again,
          obscureText: true,
          decoration: InputDecoration(
            labelText: 'Repeat password',
            errorText: _error,
          ),
          onSubmitted: (_) => _done(),
        ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      TextButton(onPressed: _done, child: const Text('Export')),
    ],
  );
}

/// The password of a locked file, or nothing when cancelled.
class _PasswordDialog extends StatefulWidget {
  const _PasswordDialog();

  @override
  State<_PasswordDialog> createState() => _PasswordDialogState();
}

class _PasswordDialogState extends State<_PasswordDialog> {
  final _password = TextEditingController();

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: const Text('This backup has a password'),
    content: TextField(
      key: const Key('password'),
      controller: _password,
      obscureText: true,
      autofocus: true,
      decoration: const InputDecoration(labelText: 'Password'),
      onSubmitted: (value) => Navigator.pop(context, value),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      TextButton(
        onPressed: () => Navigator.pop(context, _password.text),
        child: const Text('Open'),
      ),
    ],
  );
}
