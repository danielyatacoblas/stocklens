import 'package:flutter_test/flutter_test.dart';
import 'package:stocklens_bench/application/benchmark_runner.dart';
import 'package:stocklens_bench/domain/accelerator.dart';
import 'package:stocklens_bench/domain/device.dart';
import 'package:stocklens_bench/domain/entities/frame.dart';
import 'package:stocklens_bench/infrastructure/fake/demo_detector.dart';

import '../support/fakes_core.dart';

void main() {
  final frame = FrameData.rgb(2, 2, (x, y) => (0, 0, 0));

  ({BenchmarkRunner runner, FakeTicker ticker, DemoDetectorFactory factory})
  setup({FakeThermal? thermal, Set<AcceleratorKind> failing = const {}}) {
    final ticker = FakeTicker();
    final factory = DemoDetectorFactory(
      ticker: ticker,
      jitter: false,
      failing: failing,
      latency: const {
        AcceleratorKind.cpu: Duration(milliseconds: 40),
        AcceleratorKind.gpu: Duration(milliseconds: 10),
        AcceleratorKind.npu: Duration(milliseconds: 5),
      },
    );
    final runner = BenchmarkRunner(
      factory: factory,
      nextFrame: () async => frame,
      thermal: thermal ?? FakeThermal(),
      ticker: ticker,
    );
    return (runner: runner, ticker: ticker, factory: factory);
  }

  test(
    'measures each accelerator for the configured window, warmup excluded',
    () async {
      final s = setup();
      final phases = <BenchmarkPhase>{};
      final runs = await s.runner.run(
        const BenchmarkConfig(
          accelerators: [AcceleratorKind.cpu, AcceleratorKind.gpu],
          warmup: Duration(seconds: 1),
          duration: Duration(seconds: 2),
        ),
        onProgress: (p) => phases.add(p.phase),
      );
      expect(runs, hasLength(2));
      final cpu = runs[0];
      expect(cpu.requested, AcceleratorKind.cpu);
      expect(cpu.frames, 50); // 2000 ms / 40 ms
      expect(cpu.total.p50Ms, closeTo(40, 0.01));
      expect(cpu.total.p95Ms, closeTo(40, 0.01));
      expect(cpu.inference.p50Ms, closeTo(29.6, 0.01)); // 74 % of 40 ms
      expect(cpu.fps, closeTo(25, 0.01));
      expect(cpu.thermal, hasLength(3)); // t = 0, 1 and 2 s (end sample)
      expect(runs[1].frames, 200);
      expect(runs[1].fps, closeTo(100, 0.01));
      expect(
        phases,
        containsAll([
          BenchmarkPhase.warmup,
          BenchmarkPhase.measuring,
          BenchmarkPhase.done,
        ]),
      );
      // Both detectors were disposed.
      expect(s.factory.created, [AcceleratorKind.cpu, AcceleratorKind.gpu]);
    },
  );

  test('order rotates between sessions', () {
    const c = BenchmarkConfig(
      accelerators: [
        AcceleratorKind.cpu,
        AcceleratorKind.gpu,
        AcceleratorKind.npu,
      ],
      rotateBy: 4,
    );
    expect(c.order, [
      AcceleratorKind.gpu,
      AcceleratorKind.npu,
      AcceleratorKind.cpu,
    ]);
  });

  test(
    'an accelerator that cannot be built becomes a failed run, others continue',
    () async {
      final s = setup(failing: {AcceleratorKind.npu});
      final runs = await s.runner.run(
        const BenchmarkConfig(
          accelerators: [AcceleratorKind.npu, AcceleratorKind.cpu],
          warmup: Duration.zero,
          duration: Duration(seconds: 1),
        ),
      );
      expect(runs[0].failed, isTrue);
      expect(runs[0].error, contains('npu'));
      expect(runs[1].failed, isFalse);
      expect(runs[1].frames, 25);
    },
  );

  test('waits for cooldown between accelerators, bounded by cooldownMax', () async {
    const cool = ThermalSample(level: ThermalLevel.none, batteryTempC: 30);
    const hot = ThermalSample(level: ThermalLevel.moderate, batteryTempC: 34);
    // Baseline, 3 samples during run 1 (0, 1, 2 s), then hot twice, then cool.
    final thermal = FakeThermal([cool, cool, cool, hot, hot, hot, cool]);
    final s = setup(thermal: thermal);
    final cooldownTicks = <Duration>[];
    await s.runner.run(
      const BenchmarkConfig(
        accelerators: [AcceleratorKind.gpu, AcceleratorKind.npu],
        warmup: Duration.zero,
        duration: Duration(seconds: 2),
        cooldownPoll: Duration(seconds: 5),
      ),
      onProgress: (p) {
        if (p.phase == BenchmarkPhase.cooldown) {
          cooldownTicks.add(p.phaseElapsed);
        }
      },
    );
    expect(cooldownTicks, [
      Duration.zero,
      const Duration(seconds: 5),
      const Duration(seconds: 10),
    ]);
  });

  test('cooldown gives up after cooldownMax', () async {
    const cool = ThermalSample(level: ThermalLevel.none);
    const hot = ThermalSample(level: ThermalLevel.severe);
    final s = setup(thermal: FakeThermal([cool, cool, hot]));
    var ticks = 0;
    await s.runner.run(
      const BenchmarkConfig(
        accelerators: [AcceleratorKind.gpu, AcceleratorKind.npu],
        warmup: Duration.zero,
        duration: Duration(seconds: 1),
        cooldownMax: Duration(seconds: 20),
        cooldownPoll: Duration(seconds: 5),
      ),
      onProgress: (p) {
        if (p.phase == BenchmarkPhase.cooldown) ticks++;
      },
    );
    expect(ticks, 5); // 0, 5, 10, 15, 20 s
  });

  test('cancel stops early and marks the run', () async {
    final s = setup();
    final cancel = CancelToken();
    final runs = await s.runner.run(
      const BenchmarkConfig(
        accelerators: [AcceleratorKind.cpu, AcceleratorKind.gpu],
        warmup: Duration.zero,
      ),
      cancel: cancel,
      onSample: (k, ms, t) {
        if (t >= const Duration(seconds: 1)) cancel.cancel();
      },
    );
    expect(runs, hasLength(1));
    expect(runs.single.error, 'cancelled');
    expect(runs.single.frames, 25);
  });

  group('isCooledDown', () {
    const base = ThermalSample(level: ThermalLevel.light, batteryTempC: 30);
    test('same level and temp within 0.5 °C', () {
      expect(
        isCooledDown(
          base,
          const ThermalSample(level: ThermalLevel.light, batteryTempC: 30.4),
        ),
        isTrue,
      );
      expect(
        isCooledDown(
          base,
          const ThermalSample(level: ThermalLevel.light, batteryTempC: 31),
        ),
        isFalse,
      );
      expect(
        isCooledDown(
          base,
          const ThermalSample(level: ThermalLevel.moderate, batteryTempC: 30),
        ),
        isFalse,
      );
    });
    test('missing data never blocks', () {
      expect(
        isCooledDown(base, const ThermalSample(level: ThermalLevel.unknown)),
        isTrue,
      );
    });
  });

  test('battery delta and peak thermal', () async {
    final s = setup(
      thermal: FakeThermal([
        const ThermalSample(level: ThermalLevel.none, batteryTempC: 30),
        const ThermalSample(level: ThermalLevel.none, batteryTempC: 30),
        const ThermalSample(level: ThermalLevel.moderate, batteryTempC: 31.5),
        const ThermalSample(level: ThermalLevel.light, batteryTempC: 32),
      ]),
    );
    final runs = await s.runner.run(
      const BenchmarkConfig(
        accelerators: [AcceleratorKind.cpu],
        warmup: Duration.zero,
        duration: Duration(seconds: 3),
      ),
    );
    expect(runs.single.batteryDeltaC, closeTo(2, 1e-9));
    expect(runs.single.peakThermal, ThermalLevel.moderate);
  });
}
