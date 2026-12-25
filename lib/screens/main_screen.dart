import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'expenses_screen.dart';
import 'home_screen.dart';
import 'onboarding_screen.dart';
import 'prayers_screen.dart';
import 'reminders_screen.dart';
import 'tasks_screen.dart';

/// The tabs along the bottom. Settings opens from a button on Home.
class MainScreen extends StatefulWidget {
  const MainScreen({super.key, required this.phoneTimeZone});

  final String phoneTimeZone;

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  var _tab = 0;

  void _openSettings() {
    unawaited(
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => OnboardingScreen(phoneTimeZone: widget.phoneTimeZone),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: switch (_tab) {
        0 => HomeScreen(onSettings: _openSettings),
        1 => const PrayersScreen(),
        2 => const TasksScreen(),
        3 => const RemindersScreen(),
        _ => const ExpensesScreen(),
      },
      // Five names share the width, so they grow less than the rest.
      bottomNavigationBar: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.15,
        child: NavigationBar(
          selectedIndex: _tab,
          onDestinationSelected: (tab) => setState(() => _tab = tab),
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.home_outlined),
              selectedIcon: Icon(Icons.home),
              label: 'Home',
            ),
            NavigationDestination(
              icon: Icon(Icons.schedule_outlined),
              selectedIcon: Icon(Icons.watch_later),
              label: 'Prayers',
            ),
            NavigationDestination(
              icon: Icon(Icons.check_circle_outline),
              selectedIcon: Icon(Icons.check_circle),
              label: 'Tasks',
            ),
            NavigationDestination(
              icon: Icon(Icons.alarm_outlined),
              selectedIcon: Icon(Icons.alarm_on),
              label: 'Reminders',
            ),
            NavigationDestination(
              icon: Icon(Icons.account_balance_wallet_outlined),
              selectedIcon: Icon(Icons.account_balance_wallet),
              label: 'Expenses',
            ),
          ],
        ),
      ),
    );
  }
}
