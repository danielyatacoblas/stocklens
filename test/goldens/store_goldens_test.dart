import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stocklens_bench/app/app_state.dart';
import 'package:stocklens_bench/app/theme.dart';
import 'package:stocklens_bench/presentation/screens/history_screen.dart';
import 'package:stocklens_bench/presentation/screens/home_screen.dart';
import 'package:stocklens_bench/presentation/screens/onboarding_screen.dart';
import 'package:stocklens_bench/presentation/screens/scan_detail_screen.dart';

import '../support/fakes.dart';

/// Store screens on a 411x891 phone, light and dark, with the fixed demo
/// data and clock from testDeps().
Future<void> _golden(
  WidgetTester tester,
  Brightness b,
  String name,
  Widget Function(AppState) screen,
) async {
  tester.view.physicalSize = const Size(411, 891);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final state = AppState(testDeps());
  await tester.pumpWidget(
    AppScope(
      state: state,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildTheme(b),
        home: screen(state),
      ),
    ),
  );
  await tester.pumpAndSettle();
  await expectLater(
    find.byType(MaterialApp),
    matchesGoldenFile('goldens/store_${name}_${b.name}.png'),
  );
}

void main() {
  for (final b in Brightness.values) {
    testWidgets('Home ${b.name}', (tester) async {
      await _golden(
        tester,
        b,
        'home',
        (_) => const Scaffold(body: HomeScreen()),
      );
    });

    testWidgets('History ${b.name}', (tester) async {
      await _golden(
        tester,
        b,
        'history',
        (_) => const Scaffold(body: HistoryScreen()),
      );
    });

    testWidgets('ScanDetail ${b.name}', (tester) async {
      await _golden(
        tester,
        b,
        'scan_detail',
        (s) => ScanDetailScreen(scan: s.scans.latestPerShelf().first),
      );
    });

    testWidgets('Onboarding page 1 ${b.name}', (tester) async {
      await _golden(tester, b, 'onboarding', (_) => const OnboardingScreen());
    });
  }
}
