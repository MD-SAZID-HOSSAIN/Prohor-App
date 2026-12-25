import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:prayer_app/app_state.dart';
import 'package:prayer_app/backup_service.dart';
import 'package:prayer_app/data/app_database.dart';
import 'package:prayer_app/data/event_repository.dart';
import 'package:prayer_app/data/expense_repository.dart';
import 'package:prayer_app/data/prayer_log_repository.dart';
import 'package:prayer_app/data/reminder_repository.dart';
import 'package:prayer_app/data/settings.dart';
import 'package:prayer_app/data/todo_repository.dart';
import 'package:prayer_app/expense_list.dart';
import 'package:prayer_app/main.dart';
import 'package:prayer_app/prayer_marks.dart';
import 'package:prayer_app/reminder_list.dart';
import 'package:prayer_app/services/adhan_scheduler.dart';
import 'package:prayer_app/task_list.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'data/test_prefs.dart';
import 'services/fake_files.dart';
import 'services/fake_gateway.dart';

/// A real database that works under the fake clock of widget tests.
Future<Database> openWidgetTestDb() async {
  sqfliteFfiInit();
  final db = await AppDatabase.open(
    factory: databaseFactoryFfiNoIsolate,
    path: inMemoryDatabasePath,
  );
  addTearDown(db.close);
  return db;
}

class TestApp {
  TestApp(this.state, this.db);

  final AppState state;
  final Database db;

  PrayerLogRepository get log => PrayerLogRepository(db);
}

/// Starts the whole app. With [settings] it is past the first run.
Future<TestApp> pumpApp(
  WidgetTester tester, {
  Future<void> Function()? onResume,
  FakeGateway? gateway,
  AppSettings? settings,
  Database? db,
  DateTime Function()? now,
  FakeFiles? files,
  Map<String, int>? budgets,
}) async {
  // Tall enough that the whole form is on screen.
  tester.view.physicalSize = const Size(1200, 3600);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);

  final database = db ?? await openWidgetTestDb();
  final store = await openTestStore();
  if (settings != null) await store.save(settings);
  if (budgets != null) await store.saveBudgets(budgets);
  final state = AppState(store);
  await tester.pumpWidget(
    PrayerApp(
      // A new key each time, so that a second call is a fresh start.
      key: UniqueKey(),
      state: state,
      scheduler: AdhanScheduler(
        gateway: gateway ?? FakeGateway(),
        store: store,
        loadReminders: ReminderRepository(database).all,
        now: now ?? DateTime.now,
      ),
      marks: PrayerMarks(PrayerLogRepository(database)),
      tasks: TaskList(TodoRepository(database, now: now ?? DateTime.now)),
      reminders: ReminderList(ReminderRepository(database)),
      expenses: ExpenseList(
        ExpenseRepository(database, now: now ?? DateTime.now),
        EventRepository(database, now: now ?? DateTime.now),
        store,
      ),
      backup: Backup(
        db: database,
        files: files ?? FakeFiles(),
        store: store,
        now: now ?? DateTime.now,
      ),
      phoneTimeZone: 'Asia/Kolkata',
      onResume: onResume ?? () async {},
      now: now ?? DateTime.now,
    ),
  );
  await tester.pumpAndSettle();
  return TestApp(state, database);
}

/// Goes to a tab. Settings is a page opened from Home.
Future<void> openTab(WidgetTester tester, String label) async {
  if (find.byType(BackButton).evaluate().isNotEmpty) {
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
  }
  final settings = label == 'Settings';
  await tester.tap(
    find.descendant(
      of: find.byType(NavigationBar),
      matching: find.text(settings ? 'Home' : label),
    ),
  );
  await tester.pumpAndSettle();
  if (settings) {
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
  }
}
