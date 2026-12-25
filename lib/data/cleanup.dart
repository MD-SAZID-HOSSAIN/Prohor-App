import 'package:sqflite/sqflite.dart';

import 'dates.dart';

/// How long finished to-dos and past one-time reminders are kept.
const retention = Duration(days: 3);

/// Deletes what is no longer needed. Runs every time the app opens.
///
/// The cutoff is computed here, not with SQL `date('now', '-3 days')`: that
/// gives a UTC date without a time, which compares wrongly with stored strings.
///
/// prayer_log is kept forever and is not touched.
Future<void> runCleanup(DatabaseExecutor db, {required DateTime now}) async {
  final cutoff = isoLocal(now.subtract(retention));

  await db.delete(
    'todos',
    where: 'completed = 1 AND completed_at < ?',
    whereArgs: [cutoff],
  );
  await db.delete(
    'reminders',
    where: "repeat = 'none' AND remind_at < ?",
    whereArgs: [cutoff],
  );
}
