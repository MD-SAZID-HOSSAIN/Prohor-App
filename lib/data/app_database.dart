import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'dates.dart';

/// Opens the app's SQLite database and owns its schema.
class AppDatabase {
  static const schemaVersion = 6;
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
        completed_at TEXT,          -- NULL if not completed
        period       TEXT,          -- 'day' | 'week' | 'month'; NULL = no date
        due_date     TEXT,          -- 'YYYY-MM-DD', NULL = no date
        note         TEXT           -- description, NULL if none
      )
    ''');
    await db.execute('''
      CREATE TABLE reminders (
        id              INTEGER PRIMARY KEY AUTOINCREMENT,
        title           TEXT NOT NULL,
        remind_at       TEXT NOT NULL,                -- local ISO 8601
        repeat          TEXT NOT NULL DEFAULT 'none', -- 'none' | 'daily' | 'weekly'
        notification_id INTEGER NOT NULL,
        created_at      TEXT
      )
    ''');
    await _createExpenses(db);
    await _addEvents(db);
  }

  /// Added in version 3.
  static Future<void> _createExpenses(Database db) => db.execute('''
      CREATE TABLE expenses (
        id                  INTEGER PRIMARY KEY AUTOINCREMENT,
        item                TEXT NOT NULL DEFAULT '',
        category            TEXT NOT NULL,
        price_paisa         INTEGER NOT NULL,
        quantity_hundredths INTEGER NOT NULL,
        spent_on            TEXT NOT NULL,  -- 'YYYY-MM-DD'
        created_at          TEXT NOT NULL
      )
    ''');

  /// Added in version 4.
  static Future<void> _addEvents(Database db) async {
    await db.execute('''
      CREATE TABLE events (
        id              INTEGER PRIMARY KEY AUTOINCREMENT,
        name            TEXT NOT NULL,
        start_date      TEXT NOT NULL,  -- 'YYYY-MM-DD'
        end_date        TEXT NOT NULL,  -- the last day, included
        budget_paisa    INTEGER,        -- NULL = no budget
        counts_in_month INTEGER NOT NULL DEFAULT 1,
        created_at      TEXT NOT NULL
      )
    ''');
    await db.execute('ALTER TABLE expenses ADD COLUMN event_id INTEGER');
  }

  /// Added in version 6: when a reminder was added, which is how a backup
  /// knows it again after an edit. Existing ones get a time of their own.
  static Future<void> _dateReminders(Database db) async {
    await db.execute('ALTER TABLE reminders ADD COLUMN created_at TEXT');
    final now = DateTime.now();
    for (final row in await db.query('reminders', columns: ['id'])) {
      final id = row['id'] as int;
      await db.update(
        'reminders',
        {'created_at': isoLocal(now.add(Duration(microseconds: id)))},
        where: 'id = ?',
        whereArgs: [id],
      );
    }
  }

  static Future<void> _upgrade(
    Database db,
    int oldVersion,
    int newVersion,
  ) async {
    // Add one step per schema change.
    if (oldVersion < 2) {
      // Tasks can be planned. Existing ones have no date.
      await db.execute('ALTER TABLE todos ADD COLUMN period TEXT');
      await db.execute('ALTER TABLE todos ADD COLUMN due_date TEXT');
    }
    if (oldVersion < 3) await _createExpenses(db);
    if (oldVersion < 4) await _addEvents(db);
    if (oldVersion < 5) {
      // Tasks can carry a description.
      await db.execute('ALTER TABLE todos ADD COLUMN note TEXT');
    }
    if (oldVersion < 6) await _dateReminders(db);
  }
}
