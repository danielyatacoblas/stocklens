import 'package:stocklens_bench/domain/accelerator.dart';
import 'package:stocklens_bench/domain/detector.dart';
import 'package:stocklens_bench/domain/device.dart';
import 'package:stocklens_bench/domain/entities/benchmark_run.dart';

import 'fakes_core.dart';

/// Results of a 3-accelerator run with fixed numbers, for goldens.
BenchmarkSession sampleSession() {
  BenchmarkRun run(
    String k,
    double p50,
    double p95,
    double fps,
    double t0,
    double t1,
  ) {
    final kind = _report(AcceleratorKind.values.byName(k));
    return BenchmarkRun(
      requested: kind.requested,
      engine: kind,
      startedAt: DateTime.utc(2026, 12, 3, 10),
      measuredFor: const Duration(seconds: 60),
      total: LatencyStats(
        count: (fps * 60).round(),
        p50Ms: p50,
        p95Ms: p95,
        meanMs: p50 * 1.05,
      ),
      inference: LatencyStats(
        count: (fps * 60).round(),
        p50Ms: p50 * 0.7,
        p95Ms: p95 * 0.7,
        meanMs: p50 * 0.72,
      ),
      fps: fps,
      frames: (fps * 60).round(),
      thermal: [
        ThermalSample(
          level: ThermalLevel.none,
          batteryTempC: t0,
          headroom: 0.31,
        ),
        ThermalSample(
          level: ThermalLevel.light,
          batteryTempC: t1,
          headroom: 0.52,
          elapsed: const Duration(seconds: 60),
        ),
      ],
    );
  }

  return BenchmarkSession(
    device: snapdragonLike,
    appVersion: '0.1.0',
    modelName: 'EfficientDet-Lite0 float32',
    inputName: 'still synthetic shelf',
    warmup: const Duration(seconds: 5),
    duration: const Duration(seconds: 60),
    startedAt: DateTime.utc(2026, 12, 3, 10),
    runs: [
      run('cpu', 41.2, 48.9, 23.8, 31.0, 33.4),
      run('gpu', 15.7, 19.3, 61.5, 31.2, 32.6),
      run('npu', 8.1, 9.6, 118.0, 31.1, 31.9),
    ],
  );
}

EngineReport _report(AcceleratorKind k) => EngineReport(
  requested: k,
  effective: {k, if (k != AcceleratorKind.cpu) AcceleratorKind.cpu},
  fullyAccelerated: k == AcceleratorKind.cpu,
  parityDeviation: k == AcceleratorKind.cpu
      ? null
      : (k == AcceleratorKind.gpu ? 0.0004 : 0.0068),
  parityAgrees: k == AcceleratorKind.cpu ? null : true,
);
