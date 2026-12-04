import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stocklens_bench/app/theme.dart';
import 'package:stocklens_bench/application/accelerator_chain.dart';
import 'package:stocklens_bench/application/benchmark_controller.dart';
import 'package:stocklens_bench/application/metrics_aggregator.dart';
import 'package:stocklens_bench/core/design/design.dart';
import 'package:stocklens_bench/domain/accelerator.dart';
import 'package:stocklens_bench/domain/detector.dart';
import 'package:stocklens_bench/domain/device.dart';
import 'package:stocklens_bench/domain/entities/benchmark_run.dart';
import 'package:stocklens_bench/infrastructure/fake/demo_detector.dart';
import 'package:stocklens_bench/presentation/format.dart';
import 'package:stocklens_bench/presentation/widgets/accelerator_selector.dart';
import 'package:stocklens_bench/presentation/widgets/count_list.dart';
import 'package:stocklens_bench/presentation/widgets/detection_overlay.dart';
import 'package:stocklens_bench/presentation/widgets/line_chart.dart';
import 'package:stocklens_bench/presentation/widgets/metrics_overlay.dart';
import 'package:stocklens_bench/presentation/widgets/results_table.dart';

import '../support/fakes.dart';

Widget host(Widget child) => MaterialApp(
  theme: buildTheme(Brightness.light),
  home: Scaffold(body: child),
);

void main() {
  group('DetectionOverlay', () {
    testWidgets('paints one box and one chip per detection', (tester) async {
      await tester.pumpWidget(
        host(
          const Center(
            child: SizedBox(
              width: 300,
              height: 400,
              child: DetectionOverlay(detections: demoShelf),
            ),
          ),
        ),
      );
      expect(find.byType(DetectionLabelChip), findsNWidgets(demoShelf.length));
      expect(find.text('Bottle 91%'), findsOneWidget);
      expect(find.textContaining('Cup '), findsNWidgets(3));

      final painter = tester
          .widgetList<CustomPaint>(
            find.descendant(
              of: find.byType(DetectionOverlay),
              matching: find.byType(CustomPaint),
            ),
          )
          .map((c) => c.painter)
          .whereType<DetectionPainter>()
          .single;
      expect(painter.detections, hasLength(9));

      final rects = boxRects(demoShelf, const Size(300, 400));
      expect(rects, hasLength(9));
      expect(rects.first.left, closeTo(18, 1e-9));
      expect(rects.first.top, closeTo(48, 1e-9));
    });

    testWidgets('empty list paints nothing', (tester) async {
      await tester.pumpWidget(
        host(
          const SizedBox(
            width: 100,
            height: 100,
            child: DetectionOverlay(detections: []),
          ),
        ),
      );
      expect(find.byType(DetectionLabelChip), findsNothing);
    });

    test('label colour is stable per label', () {
      expect(colorForLabel('bottle'), colorForLabel('bottle'));
      expect(colorForLabel('bottle'), isNot(colorForLabel('cup')));
    });
  });

  group('CountList', () {
    testWidgets('shows per-class counts and total', (tester) async {
      await tester.pumpWidget(
        host(const CountList(counts: {'bottle': 5, 'cup': 3, 'bowl': 1})),
      );
      expect(
        tester.widget<Text>(find.byKey(const ValueKey('count-bottle'))).data,
        '5',
      );
      expect(
        tester.widget<Text>(find.byKey(const ValueKey('count-cup'))).data,
        '3',
      );
      expect(
        tester.widget<Text>(find.byKey(const ValueKey('count-bowl'))).data,
        '1',
      );
      expect(
        tester.widget<Text>(find.byKey(const ValueKey('count-total'))).data,
        '9',
      );
      expect(find.text('FROZEN'), findsNothing);
    });

    testWidgets('shows frozen badge and empty state', (tester) async {
      await tester.pumpWidget(host(const CountList(counts: {}, frozen: true)));
      expect(find.text('FROZEN'), findsOneWidget);
      expect(find.text('Nothing counted yet'), findsOneWidget);
      expect(
        tester.widget<Text>(find.byKey(const ValueKey('count-total'))).data,
        '0',
      );
    });
  });

  group('AcceleratorSelector', () {
    testWidgets('disables NPU on Tensor and shows the reason', (tester) async {
      final availability = probeAccelerators(pixelLike);
      final picked = <AcceleratorChoice>[];
      await tester.pumpWidget(
        host(
          AcceleratorSelector(
            availability: availability,
            selected: AcceleratorChoice.auto,
            onChanged: picked.add,
          ),
        ),
      );

      bool enabled(AcceleratorChoice c) => tester
          .widget<PillChip>(find.byKey(ValueKey('accel-${c.name}')))
          .enabled;
      expect(enabled(AcceleratorChoice.npu), isFalse);
      expect(enabled(AcceleratorChoice.gpu), isTrue);
      expect(enabled(AcceleratorChoice.cpu), isTrue);
      expect(enabled(AcceleratorChoice.auto), isTrue);

      final reason = availability[AcceleratorKind.npu]!.reason!;
      expect(reason, contains('Qualcomm HTP only'));
      expect(find.text('NPU (HTP) unavailable: $reason'), findsOneWidget);
      expect(
        find.ancestor(
          of: find.byKey(const ValueKey('accel-npu')),
          matching: find.byWidgetPredicate(
            (w) => w is Tooltip && w.message == reason,
          ),
        ),
        findsOneWidget,
      );

      await tester.tap(find.text('NPU'));
      await tester.pump();
      expect(picked, isEmpty);
      await tester.tap(find.text('GPU'));
      await tester.pump();
      expect(picked, [AcceleratorChoice.gpu]);
    });
  });

  group('ResultsTable', () {
    testWidgets('renders one row per run', (tester) async {
      await tester.pumpWidget(host(ResultsTable(session: sampleSession())));
      expect(find.byType(RunResultCard), findsNWidgets(3));
      expect(find.text('Fastest'), findsOneWidget);
      expect(find.text('5.1× faster than CPU'), findsOneWidget);
      expect(find.text('CPU'), findsOneWidget);
      expect(find.text('GPU + CPU'), findsOneWidget);
      expect(find.text('NPU (HTP) + CPU'), findsOneWidget);
      expect(find.text('41.2'), findsOneWidget);
      expect(find.text('+2.4'), findsOneWidget);
      expect(find.text('0.04% ✓'), findsOneWidget);
      expect(find.text('0.68% ✓'), findsOneWidget);
      expect(find.text('manual'), findsNWidgets(3));
    });

    testWidgets('shows failure and CPU fallback notes', (tester) async {
      final base = sampleSession();
      final failed = BenchmarkRun(
        requested: AcceleratorKind.npu,
        engine: null,
        startedAt: base.startedAt,
        measuredFor: Duration.zero,
        total: LatencyStats.empty,
        inference: LatencyStats.empty,
        fps: 0,
        frames: 0,
        thermal: const [],
        error: 'npu engine unavailable',
      );
      final narrowed = BenchmarkRun(
        requested: AcceleratorKind.gpu,
        engine: const EngineReport(
          requested: AcceleratorKind.gpu,
          effective: {AcceleratorKind.cpu},
        ),
        startedAt: base.startedAt,
        measuredFor: const Duration(seconds: 60),
        total: base.runs.first.total,
        inference: base.runs.first.inference,
        fps: 20,
        frames: 1200,
        thermal: const [],
      );
      final session = BenchmarkSession(
        device: base.device,
        appVersion: base.appVersion,
        modelName: base.modelName,
        inputName: base.inputName,
        warmup: base.warmup,
        duration: base.duration,
        runs: [failed, narrowed],
        startedAt: base.startedAt,
      );
      await tester.pumpWidget(host(ResultsTable(session: session)));
      expect(find.text('failed: npu engine unavailable'), findsOneWidget);
      expect(find.text('requested GPU, ran on CPU'), findsOneWidget);
      expect(find.text('CPU (fallback from GPU)'), findsOneWidget);
    });
  });

  group('MetricsOverlay', () {
    const metrics = MetricsSnapshot(
      fps: 28.5,
      total: LatencyStats(count: 120, p50Ms: 14.2, p95Ms: 19.8, meanMs: 15),
      inference: LatencyStats(count: 120, p50Ms: 10.1, p95Ms: 14, meanMs: 10.5),
      convertMeanMs: 2.1,
      postprocessMeanMs: 0.9,
      processed: 840,
      dropped: 36,
    );

    testWidgets('hides thermal rows without data', (tester) async {
      await tester.pumpWidget(host(const MetricsOverlay(metrics: metrics)));
      expect(find.text('28.5'), findsOneWidget);
      expect(find.text('36 (4.1%)'), findsOneWidget);
      expect(find.text('Battery'), findsNothing);
      expect(find.text('Headroom'), findsNothing);
      expect(find.text('SIMULATED'), findsNothing);
    });

    testWidgets('shows accelerator, thermal and demo badge', (tester) async {
      await tester.pumpWidget(
        host(
          const MetricsOverlay(
            metrics: metrics,
            engine: EngineReport(
              requested: AcceleratorKind.npu,
              effective: {AcceleratorKind.npu, AcceleratorKind.cpu},
              fullyAccelerated: false,
            ),
            thermal: ThermalSample(
              level: ThermalLevel.light,
              batteryTempC: 33.4,
              headroom: 0.52,
            ),
            isDemo: true,
            isIOS: true,
          ),
        ),
      );
      expect(find.text('NPU (Core ML) + CPU'), findsOneWidget);
      expect(find.text('Light'), findsOneWidget);
      expect(find.text('33.4 °C'), findsOneWidget);
      expect(find.text('0.52'), findsOneWidget);
      expect(find.text('SIMULATED'), findsOneWidget);
    });
  });

  testWidgets('LineChart shows axis bounds and legend', (tester) async {
    await tester.pumpWidget(
      host(
        const LineChart(
          unit: 'ms',
          series: {
            AcceleratorKind.cpu: [SeriesPoint(0, 40), SeriesPoint(1, 42)],
            AcceleratorKind.gpu: [SeriesPoint(0, 15), SeriesPoint(1, 14)],
          },
        ),
      ),
    );
    expect(find.text('42.0 ms'), findsOneWidget);
    expect(find.text('14.0 ms'), findsOneWidget);
    expect(find.text('CPU'), findsOneWidget);
    expect(find.text('GPU'), findsOneWidget);
  });

  testWidgets('AcceleratorBarChart renders one bar per run', (tester) async {
    final runs = sampleSession().runs;
    await tester.pumpWidget(
      host(
        AcceleratorBarChart(
          bars: [
            for (final r in runs)
              BarDatum(
                label: r.requested.label(),
                value: r.total.p50Ms,
                high: r.total.p95Ms,
                color: Brand.cpu,
              ),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    for (final r in runs) {
      expect(
        find.byKey(ValueKey('bar-${r.requested.label()}')),
        findsOneWidget,
      );
    }
    expect(find.text('41.2 ms'), findsOneWidget);
    expect(find.text('8.1 ms'), findsOneWidget);
    expect(find.text('NPU (HTP)'), findsOneWidget);
    // Bars grow with the value: CPU (41 ms) is taller than NPU (8 ms).
    double barHeight(String label) => tester
        .getSize(
          find
              .descendant(
                of: find.byKey(ValueKey('bar-$label')),
                matching: find.byType(Container),
              )
              .first,
        )
        .height;
    expect(barHeight('CPU'), greaterThan(barHeight('NPU (HTP)') * 3));
  });
}
