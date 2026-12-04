import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stocklens_bench/app/app_state.dart';
import 'package:stocklens_bench/app/theme.dart';
import 'package:stocklens_bench/core/design/design.dart';
import 'package:stocklens_bench/presentation/screens/benchmark_screen.dart';
import 'package:stocklens_bench/presentation/screens/history_screen.dart';
import 'package:stocklens_bench/presentation/screens/home_screen.dart';
import 'package:stocklens_bench/presentation/screens/onboarding_screen.dart';
import 'package:stocklens_bench/presentation/screens/scan_detail_screen.dart';
import 'package:stocklens_bench/presentation/screens/settings_screen.dart';

import '../support/fakes.dart';

/// A main screen to check, built from a loaded [AppState].
typedef _ScreenBuilder = Widget Function(AppState state);

final Map<String, _ScreenBuilder> _screens = {
  'Store': (_) => const Scaffold(body: HomeScreen()),
  'History': (_) => const Scaffold(body: HistoryScreen()),
  'Benchmark': (_) => const BenchmarkScreen(),
  'Settings': (_) => const SettingsScreen(),
  'Scan detail': (s) => ScanDetailScreen(scan: s.scans.latestPerShelf().first),
  'Onboarding': (_) => const OnboardingScreen(),
};

/// Pumps [screen] on a phone-sized surface (412x915 logical, dpr 2.625).
Future<void> _pump(
  WidgetTester tester,
  _ScreenBuilder screen, {
  Brightness brightness = Brightness.light,
  double textScale = 1,
}) async {
  tester.view.physicalSize = const Size(412 * 2.625, 915 * 2.625);
  tester.view.devicePixelRatio = 2.625;
  addTearDown(tester.view.reset);
  final state = AppState(testDeps())..lastSession = sampleSession();
  await state.load();
  await tester.pumpWidget(
    AppScope(
      state: state,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildTheme(brightness),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: screen(state),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// The screen's vertical scroll view, if it has one.
final _vertical = find.byWidgetPredicate(
  (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
);

/// Runs the four guidelines on what is on screen, then scrolls one
/// viewport at a time and runs them again until the end of the screen.
Future<void> _meetsGuidelines(WidgetTester tester) async {
  for (var page = 0; page < 12; page++) {
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(textContrastGuideline));
    if (_vertical.evaluate().isEmpty) return;
    final position = tester.state<ScrollableState>(_vertical.first).position;
    if (position.pixels >= position.maxScrollExtent) return;
    position.jumpTo(
      math.min(
        position.pixels + position.viewportDimension * 0.8,
        position.maxScrollExtent,
      ),
    );
    await tester.pumpAndSettle();
  }
}

void main() {
  for (final b in Brightness.values) {
    for (final entry in _screens.entries) {
      testWidgets('${entry.key} meets accessibility guidelines (${b.name})', (
        tester,
      ) async {
        final handle = tester.ensureSemantics();
        await _pump(tester, entry.value, brightness: b);
        await _meetsGuidelines(tester);
        handle.dispose();
      });
    }
  }

  testWidgets('screen titles and section titles are headers', (tester) async {
    final handle = tester.ensureSemantics();
    await _pump(tester, _screens['Settings']!);
    expect(
      tester.getSemantics(find.text('Settings').first),
      isSemantics(isHeader: true),
    );
    await _pump(tester, _screens['Scan detail']!);
    expect(
      tester.getSemantics(find.text('Products')),
      isSemantics(isHeader: true),
    );
    handle.dispose();
  });

  testWidgets('painted charts and gauges carry their values', (tester) async {
    final handle = tester.ensureSemantics();
    await _pump(tester, _screens['Scan detail']!);
    expect(
      tester.getSemantics(find.bySemanticsLabel('Shelf fill')).value,
      matches(RegExp(r'^\d+% full$')),
    );
    expect(find.bySemanticsLabel(RegExp(r'^Items counted, \d+ on ')), findsOne);

    await _pump(tester, _screens['Benchmark']!);
    final chart = tester.widget<AcceleratorBarChart>(
      find.byType(AcceleratorBarChart),
    );
    expect(chart.semanticsLabel, contains('Lowest: '));
    expect(find.bySemanticsLabel(chart.semanticsLabel), findsOne);
    handle.dispose();
  });

  testWidgets('calendar days announce the full date', (tester) async {
    final handle = tester.ensureSemantics();
    await _pump(tester, _screens['History']!);
    expect(
      find.bySemanticsLabel(RegExp(r'^Thursday, 3 December, today')),
      findsOne,
    );
    handle.dispose();
  });

  testWidgets('pills keep a 48 dp target and take taps in the margin', (
    tester,
  ) async {
    var taps = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(Brightness.light),
        home: Scaffold(
          body: Center(
            child: PillChip(
              key: const ValueKey('pill'),
              label: 'CPU',
              selected: false,
              onTap: () => taps++,
            ),
          ),
        ),
      ),
    );
    final box = tester.getRect(find.byKey(const ValueKey('pill')));
    expect(box.height, greaterThanOrEqualTo(48));
    expect(box.width, greaterThanOrEqualTo(48));
    // 2 dp below the top edge: outside the 40 dp pill, inside the target.
    await tester.tapAt(Offset(box.center.dx, box.top + 2));
    expect(taps, 1);
  });

  for (final name in const ['Store', 'Settings', 'Scan detail']) {
    testWidgets('$name has no overflow at 200% text', (tester) async {
      await _pump(tester, _screens[name]!, textScale: 2);
      expect(tester.takeException(), isNull);
    });
  }
}
