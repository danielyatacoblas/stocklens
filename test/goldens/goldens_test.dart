import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stocklens_bench/app/app_state.dart';
import 'package:stocklens_bench/app/theme.dart';
import 'package:stocklens_bench/application/metrics_aggregator.dart';
import 'package:stocklens_bench/core/design/components/bar_chart.dart';
import 'package:stocklens_bench/domain/accelerator.dart';
import 'package:stocklens_bench/domain/detector.dart';
import 'package:stocklens_bench/domain/device.dart';
import 'package:stocklens_bench/domain/entities/benchmark_run.dart';
import 'package:stocklens_bench/presentation/screens/benchmark_screen.dart';
import 'package:stocklens_bench/presentation/screens/settings_screen.dart';
import 'package:stocklens_bench/presentation/widgets/metrics_overlay.dart';
import 'package:stocklens_bench/presentation/widgets/results_table.dart';

import '../support/fakes.dart';

const _metrics = MetricsSnapshot(
  fps: 28.5,
  total: LatencyStats(count: 120, p50Ms: 14.2, p95Ms: 19.8, meanMs: 15),
  inference: LatencyStats(count: 120, p50Ms: 10.1, p95Ms: 14, meanMs: 10.5),
  convertMeanMs: 2.1,
  postprocessMeanMs: 0.9,
  processed: 840,
  dropped: 36,
);

Future<void> _surface(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
}

Widget _themed(Brightness b, Widget child) => MaterialApp(
  debugShowCheckedModeBanner: false,
  theme: buildTheme(b),
  home: Scaffold(body: child),
);

void main() {
  tearDown(() {
    final view =
        TestWidgetsFlutterBinding.instance.platformDispatcher.views.first;
    view.resetPhysicalSize();
    view.resetDevicePixelRatio();
  });

  for (final b in Brightness.values) {
    final name = b.name;

    testWidgets('MetricsOverlay $name', (tester) async {
      await _surface(tester, const Size(320, 400));
      await tester.pumpWidget(
        _themed(
          b,
          const Padding(
            padding: EdgeInsets.all(12),
            child: Align(
              alignment: Alignment.topLeft,
              child: MetricsOverlay(
                metrics: _metrics,
                engine: EngineReport(
                  requested: AcceleratorKind.gpu,
                  effective: {AcceleratorKind.gpu, AcceleratorKind.cpu},
                  fullyAccelerated: false,
                ),
                thermal: ThermalSample(
                  level: ThermalLevel.light,
                  batteryTempC: 33.4,
                  headroom: 0.52,
                ),
                isDemo: true,
              ),
            ),
          ),
        ),
      );
      await expectLater(
        find.byType(Scaffold),
        matchesGoldenFile('goldens/metrics_overlay_$name.png'),
      );
    });

    testWidgets('ResultsTable $name', (tester) async {
      await _surface(tester, const Size(411, 640));
      await tester.pumpWidget(
        _themed(
          b,
          Padding(
            padding: const EdgeInsets.all(12),
            child: SingleChildScrollView(
              child: ResultsTable(session: sampleSession()),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(Scaffold),
        matchesGoldenFile('goldens/results_table_$name.png'),
      );
    });

    Future<void> pumpTab(
      WidgetTester tester,
      Widget screen, {
      bool withSession = false,
    }) async {
      final state = AppState(testDeps());
      if (withSession) state.lastSession = sampleSession();
      await state.load();
      await tester.pumpWidget(
        AppScope(
          state: state,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: buildTheme(b),
            home: screen,
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('BenchmarkScreen idle $name', (tester) async {
      await _surface(tester, const Size(411, 1400));
      await pumpTab(tester, const BenchmarkScreen());
      await expectLater(
        find.byType(BenchmarkScreen),
        matchesGoldenFile('goldens/benchmark_idle_$name.png'),
      );
    });

    testWidgets('BenchmarkScreen with session $name', (tester) async {
      await _surface(tester, const Size(411, 1500));
      await pumpTab(tester, const BenchmarkScreen(), withSession: true);
      expect(find.byType(AcceleratorBarChart), findsOneWidget);
      await expectLater(
        find.byType(BenchmarkScreen),
        matchesGoldenFile('goldens/benchmark_session_$name.png'),
      );
    });

    testWidgets('SettingsScreen $name', (tester) async {
      await _surface(tester, const Size(411, 2000));
      await pumpTab(tester, const SettingsScreen());
      await expectLater(
        find.byType(SettingsScreen),
        matchesGoldenFile('goldens/settings_$name.png'),
      );
    });
  }
}
