import 'package:sqflite/sqflite.dart';

import 'data/backup.dart';
import 'data/settings.dart';
import 'services/backup_files.dart';

/// Saves a backup where the user chooses, and reads one back.
class Backup {
  Backup({
    required this.db,
    required this.files,
    required this.store,
    required this.now,
  });

  /// After this long the last export is pointed out as old.
  static const staleAfter = Duration(days: 30);

  final Database db;
  final BackupFiles files;
  final SettingsStore store;
  final DateTime Function() now;

  DateTime? get lastExport => store.lastExport;

  bool get isStale {
    final last = lastExport;
    return last != null && now().difference(last) > staleAfter;
  }

  /// With a [password] the file is locked with it. False if the user
  /// cancelled.
  Future<bool> export({String? password}) async {
    final time = now();
    final content = await exportBackup(db, now: time, budgets: store.budgets);
    final saved = await files.save(
      backupFileName(time),
      content,
      password: password,
    );
    if (saved) await store.saveLastExport(time);
    return saved;
  }

  /// [askPassword] is used for a locked file; null from it cancels. Returns
  /// null if the user cancelled. Throws a [FormatException] for a bad file and
  /// [WrongPassword] for a wrong one.
  Future<ImportSummary?> import({
    required Future<String?> Function() askPassword,
  }) async {
    String? content;
    try {
      content = await files.open();
    } on LockedBackup {
      final password = await askPassword();
      if (password == null) return null;
      content = await files.unlock(password);
    }
    if (content == null) return null;
    final added = await importBackup(db, content);
    // A budget already set on this phone stays.
    await store.saveBudgets({...backupBudgets(content), ...store.budgets});
    return added;
  }
}
