import 'package:material_ui/material_ui.dart';

import '../domain/entities/shelf_scan.dart';
import '../presentation/screens/about_screen.dart';
import '../presentation/screens/count_screen.dart';
import '../presentation/screens/onboarding_screen.dart';
import '../presentation/screens/results_screen.dart';
import '../presentation/screens/scan_detail_screen.dart';
import '../presentation/shell/app_shell.dart';
import 'app_state.dart';
import '../core/design/tokens.dart';
import 'theme.dart';

abstract final class Routes {
  /// Onboarding gate, then the tab shell (Home, History, Benchmark, Settings).
  static const home = '/';
  static const count = '/count';
  static const results = '/results';
  static const about = '/about';
  static const onboarding = '/onboarding';

  /// Arguments: [ShelfScan].
  static const scanDetail = '/scan';
}

class StockLensApp extends StatelessWidget {
  const StockLensApp({
    super.key,
    required this.state,
    this.themeMode,
    this.brandFonts = false,
  });

  final AppState state;

  /// Forces a theme (tests, goldens). Null follows Settings > Appearance.
  final ThemeMode? themeMode;

  /// Manrope via google_fonts. Off in tests (no network there).
  final bool brandFonts;

  @override
  Widget build(BuildContext context) {
    return AppScope(
      state: state,
      child: ListenableBuilder(
        listenable: state.settings,
        builder: (context, _) => _app(themeMode ?? state.settings.themeMode),
      ),
    );
  }

  Widget _app(ThemeMode mode) {
    return MaterialApp(
      title: 'StockLens',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(Brightness.light, brandFonts: brandFonts),
      darkTheme: buildTheme(Brightness.dark, brandFonts: brandFonts),
      themeMode: mode,
      // Cross-fade colors when the theme changes.
      themeAnimationDuration: Motion.slow,
      themeAnimationCurve: Motion.curve,
      initialRoute: Routes.home,
      routes: {
        Routes.home: (_) => const RootGate(),
        Routes.count: (_) => const CountScreen(),
        Routes.results: (_) => const ResultsScreen(),
        Routes.about: (_) => const AboutScreen(),
        Routes.onboarding: (_) => const OnboardingScreen(),
      },
      onGenerateRoute: (settings) => switch (settings.name) {
        Routes.scanDetail => MaterialPageRoute<void>(
          settings: settings,
          builder: (_) =>
              ScanDetailScreen(scan: settings.arguments! as ShelfScan),
        ),
        _ => null,
      },
    );
  }
}

/// Shows the onboarding on first launch, then the tab shell.
class RootGate extends StatefulWidget {
  const RootGate({super.key});

  @override
  State<RootGate> createState() => _RootGateState();
}

class _RootGateState extends State<RootGate> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final s = AppScope.read(context);
      if (s.onboardingDone == null) s.loadOnboarding();
    });
  }

  @override
  Widget build(BuildContext context) {
    final done = AppScope.of(context).onboardingDone;
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 350),
      child: switch (done) {
        null => const Scaffold(key: ValueKey('loading')),
        false => const OnboardingScreen(key: ValueKey('onboarding')),
        true => const AppShell(key: ValueKey('shell')),
      },
    );
  }
}
