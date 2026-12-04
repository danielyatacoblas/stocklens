import 'package:material_ui/material_ui.dart';

import '../../app/app.dart';
import '../../app/app_state.dart';
import '../screens/benchmark_screen.dart';
import '../screens/history_screen.dart';
import '../screens/home_screen.dart';
import '../screens/settings_screen.dart';

/// Bottom navigation (Home, History, Benchmark, Settings) plus the
/// "Scan shelf" action that opens the camera.
class AppShell extends StatefulWidget {
  const AppShell({super.key, this.initialTab = 0});

  final int initialTab;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  late int _tab = widget.initialTab;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => AppScope.read(context).load(),
    );
  }

  void _openScan() => Navigator.of(context).pushNamed(Routes.count);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _tab,
        children: [
          HomeScreen(
            onScan: _openScan,
            onOpenHistory: () => setState(() => _tab = 1),
          ),
          const HistoryScreen(),
          const BenchmarkScreen(),
          const SettingsScreen(),
        ],
      ),
      floatingActionButton: _tab <= 1
          ? FloatingActionButton.extended(
              key: const ValueKey('scan-fab'),
              onPressed: _openScan,
              icon: const Icon(Icons.center_focus_strong_rounded),
              label: const Text('Scan shelf'),
            )
          : null,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.storefront_outlined),
            selectedIcon: Icon(Icons.storefront),
            label: 'Store',
          ),
          NavigationDestination(
            icon: Icon(Icons.calendar_month_outlined),
            selectedIcon: Icon(Icons.calendar_month),
            label: 'History',
          ),
          NavigationDestination(
            icon: Icon(Icons.speed_outlined),
            selectedIcon: Icon(Icons.speed),
            label: 'Benchmark',
          ),
          NavigationDestination(
            icon: Icon(Icons.tune_outlined),
            selectedIcon: Icon(Icons.tune),
            label: 'Settings',
          ),
        ],
      ),
    );
  }
}
