import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stocklens_bench/app/app.dart';
import 'package:stocklens_bench/app/app_state.dart';
import 'package:stocklens_bench/app/theme.dart';
import 'package:stocklens_bench/core/design/components/bar_chart.dart';
import 'package:stocklens_bench/domain/entities/shelf_scan.dart';
import 'package:stocklens_bench/presentation/screens/about_screen.dart';
import 'package:stocklens_bench/presentation/screens/benchmark_screen.dart';
import 'package:stocklens_bench/presentation/screens/count_screen.dart';
import 'package:stocklens_bench/presentation/screens/results_screen.dart';
import 'package:stocklens_bench/presentation/screens/settings_screen.dart';
import 'package:stocklens_bench/presentation/widgets/metrics_overlay.dart';
import 'package:stocklens_bench/presentation/widgets/results_table.dart';
import 'package:stocklens_bench/presentation/widgets/save_scan_sheet.dart';

import '../support/fakes.dart';

Future<AppState> pumpScreen(
  WidgetTester tester,
  Widget screen, {
  AppState? state,
}) async {
  final s = state ?? AppState(testDeps());
  await s.load();
  await tester.pumpWidget(
    AppScope(
      state: s,
      child: MaterialApp(theme: buildTheme(Brightness.light), home: screen),
    ),
  );
  return s;
}

/// Records route names as they are pushed or swapped in.
class _RouteLog extends NavigatorObserver {
  final names = <String?>[];

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      names.add(route.settings.name);

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) =>
      names.add(newRoute?.settings.name);
}

/// The camera screen never settles (frame timer): pump in small steps.
Future<void> _pumpFor(WidgetTester tester, int steps) async {
  for (var i = 0; i < steps; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  testWidgets('Results shows empty state without a session', (tester) async {
    await pumpScreen(tester, const ResultsScreen());
    expect(find.text('No results yet. Run a benchmark first.'), findsOneWidget);
    expect(find.byType(ResultsTable), findsNothing);
  });

  testWidgets('Results shows header, table and methodology', (tester) async {
    final state = AppState(testDeps())..lastSession = sampleSession();
    await pumpScreen(tester, const ResultsScreen(), state: state);
    expect(find.byType(ResultsTable), findsOneWidget);
    expect(find.text('samsung SM-S911B'), findsOneWidget);
    expect(find.textContaining('Warmup 5 s discarded'), findsOneWidget);
    expect(find.byKey(const ValueKey('results-export')), findsOneWidget);
  });

  testWidgets('Settings updates threshold, classes and duration', (
    tester,
  ) async {
    final state = await pumpScreen(tester, const SettingsScreen());
    await tester.ensureVisible(find.byKey(const ValueKey('class-bottle')));
    await tester.tap(find.byKey(const ValueKey('class-bottle')));
    await tester.pump();
    expect(state.settings.countClasses, {'bottle'});
    await tester.ensureVisible(find.text('30 s'));
    await tester.tap(find.text('30 s'));
    await tester.pump();
    expect(state.settings.benchmarkDuration, const Duration(seconds: 30));
    expect(find.textContaining('NPU (HTP) unavailable: '), findsOneWidget);
  });

  testWidgets('About lists model, licenses and privacy', (tester) async {
    await pumpScreen(tester, const AboutScreen());
    expect(find.text('EfficientDet-Lite0 float32'), findsOneWidget);
    expect(find.text('flutter_litert 4.2.0'), findsOneWidget);
    expect(
      find.textContaining('Frames never leave the device'),
      findsOneWidget,
    );
    expect(find.text('Open-source licenses'), findsOneWidget);
  });

  testWidgets('Settings clears sample data', (tester) async {
    final state = await pumpScreen(tester, const SettingsScreen());
    expect(state.scans.hasSampleData, isTrue);
    final clear = find.byKey(const ValueKey('settings-clear-samples'));
    await tester.ensureVisible(clear);
    await tester.tap(clear);
    await tester.pump();
    expect(state.scans.hasSampleData, isFalse);
    expect(clear, findsNothing);
    expect(find.textContaining('Sample data cleared'), findsOneWidget);
  });

  testWidgets('Benchmark shows the bar chart for the last session', (
    tester,
  ) async {
    final state = AppState(testDeps())..lastSession = sampleSession();
    await pumpScreen(tester, const BenchmarkScreen(), state: state);
    await tester.pumpAndSettle();
    expect(find.byType(AcceleratorBarChart), findsOneWidget);
    expect(find.byKey(const ValueKey('bench-results')), findsOneWidget);
    expect(find.text('No session yet'), findsNothing);
  });

  testWidgets('Benchmark explains the method before the first session', (
    tester,
  ) async {
    await pumpScreen(tester, const BenchmarkScreen());
    await tester.pumpAndSettle();
    expect(find.text('No session yet'), findsOneWidget);
    expect(find.byType(AcceleratorBarChart), findsNothing);
    expect(find.byKey(const ValueKey('bench-start')), findsOneWidget);
  });

  testWidgets('Count: save scan adds it to the shelf and opens the detail', (
    tester,
  ) async {
    final state = AppState(testDeps());
    await state.load();
    final log = _RouteLog();
    await tester.pumpWidget(
      AppScope(
        state: state,
        child: MaterialApp(
          theme: buildTheme(Brightness.light),
          navigatorObservers: [log],
          home: const CountScreen(),
          onGenerateRoute: (s) => s.name == Routes.scanDetail
              ? MaterialPageRoute<void>(
                  settings: s,
                  builder: (_) => Scaffold(
                    body: Text('detail ${(s.arguments! as ShelfScan).total}'),
                  ),
                )
              : null,
        ),
      ),
    );
    await _pumpFor(tester, 10);
    String count(String k) =>
        tester.widget<Text>(find.byKey(ValueKey('count-$k'))).data!;
    expect(count('bottle'), '5');
    expect(count('total'), '9');
    expect(find.text('Simulated engine · sample shelf'), findsOneWidget);

    // Metrics toggle.
    expect(find.byType(MetricsOverlay), findsNothing);
    await tester.tap(find.byKey(const ValueKey('count-metrics')));
    await _pumpFor(tester, 4);
    expect(find.byType(MetricsOverlay), findsOneWidget);

    // Save: pick a shelf in the sheet.
    final before = state.scans.scans.length;
    await tester.tap(find.byKey(const ValueKey('count-save')));
    await _pumpFor(tester, 6);
    expect(find.byType(SaveScanSheet), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('save-shelf-a2')));
    await _pumpFor(tester, 15);

    expect(state.scans.scans, hasLength(before + 1));
    final scan = state.scans.scans.firstWhere((s) => !s.isSample);
    expect(scan.shelf.id, 'a2');
    expect(scan.total, 9);
    expect(scan.counts, {'bottle': 5, 'cup': 3, 'bowl': 1});
    expect(scan.accelerator, isNotEmpty);
    expect(log.names.last, Routes.scanDetail);
    expect(find.text('detail 9'), findsOneWidget);
    expect(find.byType(CountScreen), findsNothing);
  });

  for (final size in const [Size(360, 800), Size(411, 891)]) {
    for (final b in Brightness.values) {
      testWidgets(
        'No overflow at ${size.width.toInt()}x${size.height.toInt()} ${b.name}',
        (tester) async {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);
          Future<void> show(
            Widget screen, {
            BenchmarkSessionSetter? setup,
            bool live = false,
          }) async {
            final state = AppState(testDeps());
            setup?.call(state);
            await state.load();
            await tester.pumpWidget(
              AppScope(
                state: state,
                child: MaterialApp(theme: buildTheme(b), home: screen),
              ),
            );
            if (live) {
              await _pumpFor(tester, 10);
              await tester.tap(find.byKey(const ValueKey('count-metrics')));
              await _pumpFor(tester, 4);
              await tester.pumpWidget(const SizedBox());
              await _pumpFor(tester, 2);
            } else {
              await tester.pumpAndSettle();
            }
          }

          await show(const BenchmarkScreen());
          await show(
            const BenchmarkScreen(),
            setup: (s) => s.lastSession = sampleSession(),
          );
          await show(
            const ResultsScreen(),
            setup: (s) => s.lastSession = sampleSession(),
          );
          await show(const SettingsScreen());
          await show(const AboutScreen());
          await show(const CountScreen(), live: true);
        },
      );
    }
  }
}

typedef BenchmarkSessionSetter = void Function(AppState state);
