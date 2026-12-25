import 'dart:async';

import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import 'app_state.dart';
import 'backup_service.dart';
import 'data/app_database.dart';
import 'data/cleanup.dart';
import 'data/event_repository.dart';
import 'data/expense_repository.dart';
import 'data/prayer_log_repository.dart';
import 'data/reminder_repository.dart';
import 'data/settings.dart';
import 'data/todo_repository.dart';
import 'expense_list.dart';
import 'prayer_marks.dart';
import 'reminder_list.dart';
import 'screens/main_screen.dart';
import 'screens/onboarding_screen.dart';
import 'services/backup_files.dart';
import 'services/adhan_scheduler.dart';
import 'services/local_notification_gateway.dart';
import 'task_list.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  tz_data.initializeTimeZones();
  final phoneTimeZone = await followPhoneTimeZone();

  final db = await AppDatabase.open();
  Future<void> cleanUp() => runCleanup(db, now: DateTime.now());
  await cleanUp();

  final store = await SettingsStore.open();
  runApp(
    PrayerApp(
      state: AppState(store),
      scheduler: AdhanScheduler(
        gateway: await LocalNotificationGateway.open(),
        store: store,
        loadReminders: ReminderRepository(db).all,
      ),
      marks: PrayerMarks(PrayerLogRepository(db)),
      tasks: TaskList(TodoRepository(db)),
      reminders: ReminderList(ReminderRepository(db)),
      expenses: ExpenseList(ExpenseRepository(db), EventRepository(db), store),
      backup: Backup(
        db: db,
        files: const AndroidBackupFiles(),
        store: store,
        now: DateTime.now,
      ),
      phoneTimeZone: phoneTimeZone,
      onResume: () async {
        // The phone may have travelled since the app was started.
        await followPhoneTimeZone();
        await cleanUp();
      },
    ),
  );
}

/// Reminders are wall-clock times on this phone, so the app keeps to the
/// phone's zone. Returns it.
Future<String> followPhoneTimeZone([
  Future<String> Function() read = readPhoneTimeZone,
]) async {
  final zone = await read();
  tz.setLocalLocation(tz.getLocation(zone));
  return zone;
}

/// The phone's IANA time zone, or Dhaka's if it cannot be read.
Future<String> readPhoneTimeZone() async {
  try {
    final name = (await FlutterTimezone.getLocalTimezone()).identifier;
    tz.getLocation(name);
    return name;
  } catch (error) {
    debugPrint('Could not read the phone time zone: $error');
    return districtTimeZone;
  }
}

class PrayerApp extends StatefulWidget {
  const PrayerApp({
    super.key,
    required this.state,
    required this.scheduler,
    required this.marks,
    required this.tasks,
    required this.reminders,
    required this.expenses,
    required this.backup,
    required this.phoneTimeZone,
    required this.onResume,
    this.now = DateTime.now,
  });

  final AppState state;
  final AdhanScheduler scheduler;
  final PrayerMarks marks;
  final TaskList tasks;
  final ReminderList reminders;
  final ExpenseList expenses;
  final Backup backup;
  final String phoneTimeZone;

  /// The clock the screens read; tests set their own.
  final Clock now;

  /// Called when the app returns to the foreground without restarting.
  final Future<void> Function() onResume;

  @override
  State<PrayerApp> createState() => _PrayerAppState();
}

class _PrayerAppState extends State<PrayerApp> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onResume: () async {
        await widget.onResume();
        // Cleanup may just have removed old tasks and reminders.
        await widget.tasks.load();
        await widget.reminders.load();
        _reschedule();
      },
    );
    // Adhan is rebuilt on every start and after every change of settings.
    widget.state.addListener(_reschedule);
    _reschedule();
    widget.reminders.onSaved = _reschedule;
    unawaited(widget.tasks.load());
    unawaited(widget.reminders.load());
    unawaited(widget.expenses.load());
  }

  @override
  void dispose() {
    widget.state.removeListener(_reschedule);
    _lifecycle.dispose();
    super.dispose();
  }

  void _reschedule() => unawaited(widget.scheduler.rebuild());

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: widget.state),
        ChangeNotifierProvider.value(value: widget.scheduler),
        ChangeNotifierProvider.value(value: widget.marks),
        ChangeNotifierProvider.value(value: widget.tasks),
        ChangeNotifierProvider.value(value: widget.reminders),
        ChangeNotifierProvider.value(value: widget.expenses),
        Provider<Backup>.value(value: widget.backup),
        Provider<Clock>.value(value: widget.now),
      ],
      child: ValueListenableBuilder(
        valueListenable: widget.state.themeMode,
        builder: (context, mode, _) => MaterialApp(
          title: 'Prohor',
          theme: appTheme(Brightness.light),
          darkTheme: appTheme(Brightness.dark),
          themeMode: mode,
          home: Consumer<AppState>(
            builder: (context, state, _) => state.settings == null
                ? OnboardingScreen(phoneTimeZone: widget.phoneTimeZone)
                : MainScreen(phoneTimeZone: widget.phoneTimeZone),
          ),
        ),
      ),
    );
  }
}
