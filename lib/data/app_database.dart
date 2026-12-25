import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

/// Opens the app's SQLite database and owns its schema.
class AppDatabase {
  static const schemaVersion = 1;
  static const fileName = 'prayer_app.db';

  /// The app calls this with no arguments. Tests pass their own [factory],
  /// [path] and [version].
  static Future<Database> open({
    DatabaseFactory? factory,
    String? path,
    int version = schemaVersion,
  }) async {
    final dbFactory = factory ?? databaseFactory;
    return dbFactory.openDatabase(
      path ?? p.join(await dbFactory.getDatabasesPath(), fileName),
      options: OpenDatabaseOptions(
        version: version,
        onCreate: _create,
        onUpgrade: _upgrade,
      ),
    );
  }

  static Future<void> _create(Database db, int version) async {
    // Kept forever: never add a DELETE for this table.
    await db.execute('''
      CREATE TABLE prayer_log (
        date    TEXT PRIMARY KEY,  -- 'YYYY-MM-DD', local date
        fajr    INTEGER,           -- NULL = not marked, 1 = prayed, 2 = qada/missed
        dhuhr   INTEGER,
        asr     INTEGER,
        maghrib INTEGER,
        isha    INTEGER,
        witr    INTEGER            -- optional, stays NULL if not needed
      )
    ''');
    await db.execute('''
      CREATE TABLE todos (
        id           INTEGER PRIMARY KEY AUTOINCREMENT,
        title        TEXT NOT NULL,
        completed    INTEGER NOT NULL DEFAULT 0,
        created_at   TEXT NOT NULL,
        completed_at TEXT           -- NULL if not completed
      )
    ''');
    await db.execute('''
      CREATE TABLE reminders (
        id              INTEGER PRIMARY KEY AUTOINCREMENT,
        title           TEXT NOT NULL,
        remind_at       TEXT NOT NULL,                -- local ISO 8601
        repeat          TEXT NOT NULL DEFAULT 'none', -- 'none' | 'daily' | 'weekly'
        notification_id INTEGER NOT NULL
      )
    ''');
  }

  static Future<void> _upgrade(
    Database db,
    int oldVersion,
    int newVersion,
  ) async {
    // Add one step per schema change, for example:
    // if (oldVersion < 2) await db.execute('ALTER TABLE ...');
  }
}
