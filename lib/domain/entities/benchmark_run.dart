import '../accelerator.dart';
import '../detector.dart';
import '../device.dart';

/// Summary of a latency sample set, in milliseconds.
class LatencyStats {
  const LatencyStats({
    required this.count,
    required this.p50Ms,
    required this.p95Ms,
    required this.meanMs,
  });

  static const empty = LatencyStats(count: 0, p50Ms: 0, p95Ms: 0, meanMs: 0);

  final int count;
  final double p50Ms;
  final double p95Ms;
  final double meanMs;

  Map<String, Object> toMap() => {
    'count': count,
    'p50Ms': p50Ms,
    'p95Ms': p95Ms,
    'meanMs': meanMs,
  };
}

/// One accelerator measured for a fixed time on the same input.
class BenchmarkRun {
  const BenchmarkRun({
    required this.requested,
    required this.engine,
    required this.startedAt,
    required this.measuredFor,
    required this.total,
    required this.inference,
    required this.fps,
    required this.frames,
    required this.thermal,
    this.error,
  });

  final AcceleratorKind requested;

  /// Null when the engine could not be built (see [error]).
  final EngineReport? engine;
  final DateTime startedAt;

  /// Length of the measured window (warmup excluded).
  final Duration measuredFor;

  /// End-to-end per frame: conversion + inference + postprocess.
  final LatencyStats total;

  /// Model execution only.
  final LatencyStats inference;
  final double fps;
  final int frames;

  /// Samples taken during the measured window, ~1 per second.
  final List<ThermalSample> thermal;
  final String? error;

  bool get failed => error != null;

  ThermalSample? get thermalStart => thermal.isEmpty ? null : thermal.first;
  ThermalSample? get thermalEnd => thermal.isEmpty ? null : thermal.last;

  /// Battery temperature change over the run, °C. Null when not available.
  double? get batteryDeltaC {
    final a = thermalStart?.batteryTempC;
    final b = thermalEnd?.batteryTempC;
    return a == null || b == null ? null : b - a;
  }

  ThermalLevel get peakThermal => thermal.isEmpty
      ? ThermalLevel.unknown
      : thermal
            .map((s) => s.level)
            .where((l) => l != ThermalLevel.unknown)
            .fold(ThermalLevel.none, (a, b) => b.index > a.index ? b : a);

  Map<String, Object?> toMap() => {
    'requested': requested.name,
    'engine': engine?.toMap(),
    'startedAt': startedAt.toIso8601String(),
    'measuredMs': measuredFor.inMilliseconds,
    'total': total.toMap(),
    'inference': inference.toMap(),
    'fps': fps,
    'frames': frames,
    'batteryDeltaC': batteryDeltaC,
    'peakThermal': peakThermal.name,
    'thermal': thermal.map((s) => s.toMap()).toList(),
    'error': error,
  };
}

/// A full benchmark session: several accelerators on one device.
class BenchmarkSession {
  const BenchmarkSession({
    required this.device,
    required this.appVersion,
    required this.modelName,
    required this.inputName,
    required this.warmup,
    required this.duration,
    required this.runs,
    required this.startedAt,
  });

  final DeviceInfo device;
  final String appVersion;
  final String modelName;
  final String inputName;
  final Duration warmup;
  final Duration duration;
  final List<BenchmarkRun> runs;
  final DateTime startedAt;

  Map<String, Object?> toMap() => {
    'schema': 'stocklens-bench/1',
    'startedAt': startedAt.toIso8601String(),
    'appVersion': appVersion,
    'model': modelName,
    'input': inputName,
    'warmupMs': warmup.inMilliseconds,
    'durationMs': duration.inMilliseconds,
    'device': device.toMap(),
    'runs': runs.map((r) => r.toMap()).toList(),
  };
}
