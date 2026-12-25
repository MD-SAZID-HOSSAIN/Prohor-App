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

  /// False if the user cancelled.
  Future<bool> export() async {
    final time = now();
    final content = await exportBackup(db, now: time);
    final saved = await files.save(backupFileName(time), content);
    if (saved) await store.saveLastExport(time);
    return saved;
  }

  /// Null if the user cancelled. Throws a [FormatException] for a bad file.
  Future<ImportSummary?> import() async {
    final content = await files.open();
    return content == null ? null : importBackup(db, content);
  }
}
