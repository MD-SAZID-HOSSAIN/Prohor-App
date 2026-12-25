import 'package:material_ui/material_ui.dart';

import 'home_screen.dart';
import 'onboarding_screen.dart';
import 'prayers_screen.dart';
import 'reminders_screen.dart';
import 'tasks_screen.dart';

/// The tabs along the bottom.
class MainScreen extends StatefulWidget {
  const MainScreen({super.key, required this.phoneTimeZone});

  final String phoneTimeZone;

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  var _tab = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: switch (_tab) {
        0 => const HomeScreen(),
        1 => const PrayersScreen(),
        2 => const TasksScreen(),
        3 => const RemindersScreen(),
        _ => OnboardingScreen(phoneTimeZone: widget.phoneTimeZone),
      },
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (tab) => setState(() => _tab = tab),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home), label: 'Home'),
          NavigationDestination(icon: Icon(Icons.schedule), label: 'Prayers'),
          NavigationDestination(icon: Icon(Icons.checklist), label: 'Tasks'),
          NavigationDestination(icon: Icon(Icons.alarm), label: 'Reminders'),
          NavigationDestination(icon: Icon(Icons.settings), label: 'Settings'),
        ],
      ),
    );
  }
}
