import '../domain/accelerator.dart';
import '../domain/detector.dart';
import '../domain/device.dart';
import '../domain/entities/benchmark_run.dart';
import '../domain/entities/frame.dart';
import 'metrics_aggregator.dart';

class BenchmarkConfig {
  const BenchmarkConfig({
    required this.accelerators,
    this.warmup = const Duration(seconds: 5),
    this.duration = const Duration(seconds: 60),
    this.cooldownMax = const Duration(minutes: 3),
    this.cooldownPoll = const Duration(seconds: 5),
    this.thermalEvery = const Duration(seconds: 1),
    this.rotateBy = 0,
    this.minScore = 0.4,
  });

  final List<AcceleratorKind> accelerators;

  /// Discarded: JIT, caches and clocks settle here.
  final Duration warmup;
  final Duration duration;

  /// Longest wait for the phone to return to its starting thermal state
  /// between accelerators.
  final Duration cooldownMax;
  final Duration cooldownPoll;
  final Duration thermalEvery;

  /// Rotates the accelerator order so the same one is not always measured
  /// on a cold phone.
  final int rotateBy;
  final double minScore;

  List<AcceleratorKind> get order {
    if (accelerators.isEmpty) return const [];
    final n = rotateBy % accelerators.length;
    return [...accelerators.skip(n), ...accelerators.take(n)];
  }
}

enum BenchmarkPhase { cooldown, preparing, warmup, measuring, done }

class BenchmarkProgress {
  const BenchmarkProgress({
    required this.phase,
    required this.accelerator,
    required this.index,
    required this.total,
    required this.phaseElapsed,
    required this.phaseLength,
    this.lastLatencyMs,
    this.thermal,
  });

  final BenchmarkPhase phase;
  final AcceleratorKind? accelerator;
  final int index;
  final int total;
  final Duration phaseElapsed;
  final Duration phaseLength;
  final double? lastLatencyMs;
  final ThermalSample? thermal;

  double get phaseFraction => phaseLength.inMicroseconds == 0
      ? 0
      : (phaseElapsed.inMicroseconds / phaseLength.inMicroseconds).clamp(0, 1);
}

class CancelToken {
  bool _cancelled = false;
  bool get isCancelled => _cancelled;
  void cancel() => _cancelled = true;
}

/// Runs the same input through several accelerators for a fixed time each.
///
/// Rules (README, "Methodology"): warmup discarded, fixed measured window,
/// cooldown until the starting thermal state is back (bounded), one
/// thermal sample per second, frames processed back to back.
class BenchmarkRunner {
  BenchmarkRunner({
    required this.factory,
    required this.nextFrame,
    required this.thermal,
    required this.ticker,
  });

  final DetectorFactory factory;

  /// Next input frame: a fixed clip or the latest camera frame.
  final Future<FrameData> Function() nextFrame;
  final ThermalSource thermal;
  final Ticker ticker;

  Future<List<BenchmarkRun>> run(
    BenchmarkConfig config, {
    void Function(BenchmarkProgress p)? onProgress,
    void Function(AcceleratorKind kind, double latencyMs, Duration t)? onSample,
    void Function(AcceleratorKind kind, ThermalSample s)? onThermal,
    CancelToken? cancel,
  }) async {
    final order = config.order;
    final runs = <BenchmarkRun>[];
    final baseline = await thermal.read();

    for (var i = 0; i < order.length; i++) {
      if (cancel?.isCancelled ?? false) break;
      final kind = order[i];
      void progress(
        BenchmarkPhase phase,
        Duration elapsed,
        Duration length, {
        double? latency,
        ThermalSample? t,
      }) => onProgress?.call(
        BenchmarkProgress(
          phase: phase,
          accelerator: kind,
          index: i,
          total: order.length,
          phaseElapsed: elapsed,
          phaseLength: length,
          lastLatencyMs: latency,
          thermal: t,
        ),
      );

      if (i > 0) {
        await _cooldown(baseline, config, cancel, (e, t) {
          progress(BenchmarkPhase.cooldown, e, config.cooldownMax, t: t);
        });
      }
      if (cancel?.isCancelled ?? false) break;

      progress(BenchmarkPhase.preparing, Duration.zero, Duration.zero);
      final startedAt = DateTime.now();
      Detector detector;
      try {
        detector = await factory.create(kind);
      } catch (e) {
        runs.add(_failed(kind, startedAt, e));
        continue;
      }

      try {
        // Warmup, discarded.
        final warmStart = ticker.elapsed;
        while (ticker.elapsed - warmStart < config.warmup) {
          if (cancel?.isCancelled ?? false) break;
          final r = await detector.detect(
            await nextFrame(),
            minScore: config.minScore,
          );
          progress(
            BenchmarkPhase.warmup,
            ticker.elapsed - warmStart,
            config.warmup,
            latency: r.timings.totalUs / 1000,
          );
        }

        // Measured window.
        final totals = <int>[];
        final inferences = <int>[];
        final samples = <ThermalSample>[];
        final start = ticker.elapsed;
        var nextThermal = Duration.zero;
        while (true) {
          if (cancel?.isCancelled ?? false) break;
          final t = ticker.elapsed - start;
          if (t >= nextThermal) {
            final s = (await thermal.read()).at(t);
            samples.add(s);
            onThermal?.call(kind, s);
            nextThermal += config.thermalEvery;
          }
          if (ticker.elapsed - start >= config.duration) break;
          final r = await detector.detect(
            await nextFrame(),
            minScore: config.minScore,
          );
          totals.add(r.timings.totalUs);
          inferences.add(r.timings.inferenceUs);
          final now = ticker.elapsed - start;
          onSample?.call(kind, r.timings.totalUs / 1000, now);
          progress(
            BenchmarkPhase.measuring,
            now,
            config.duration,
            latency: r.timings.totalUs / 1000,
            t: samples.last,
          );
        }
        final measured = ticker.elapsed - start;
        runs.add(
          BenchmarkRun(
            requested: kind,
            engine: detector.report,
            startedAt: startedAt,
            measuredFor: measured,
            total: latencyStatsUs(totals),
            inference: latencyStatsUs(inferences),
            fps: measured.inMicroseconds == 0
                ? 0
                : totals.length * 1e6 / measured.inMicroseconds,
            frames: totals.length,
            thermal: samples,
            error: (cancel?.isCancelled ?? false) ? 'cancelled' : null,
          ),
        );
      } catch (e) {
        runs.add(_failed(kind, startedAt, e, engine: detector.report));
      } finally {
        await detector.dispose();
      }
    }
    onProgress?.call(
      BenchmarkProgress(
        phase: BenchmarkPhase.done,
        accelerator: null,
        index: order.length,
        total: order.length,
        phaseElapsed: Duration.zero,
        phaseLength: Duration.zero,
      ),
    );
    return runs;
  }

  Future<void> _cooldown(
    ThermalSample baseline,
    BenchmarkConfig config,
    CancelToken? cancel,
    void Function(Duration elapsed, ThermalSample s) onTick,
  ) async {
    final start = ticker.elapsed;
    while (true) {
      final s = await thermal.read();
      final elapsed = ticker.elapsed - start;
      onTick(elapsed, s);
      if (isCooledDown(baseline, s)) return;
      if (elapsed >= config.cooldownMax || (cancel?.isCancelled ?? false)) {
        return;
      }
      await ticker.wait(config.cooldownPoll);
    }
  }

  BenchmarkRun _failed(
    AcceleratorKind kind,
    DateTime startedAt,
    Object e, {
    EngineReport? engine,
  }) => BenchmarkRun(
    requested: kind,
    engine: engine,
    startedAt: startedAt,
    measuredFor: Duration.zero,
    total: LatencyStats.empty,
    inference: LatencyStats.empty,
    fps: 0,
    frames: 0,
    thermal: const [],
    error: e.toString().split('\n').first,
  );
}

/// True when [now] is back at (or below) the [baseline] thermal state and the
/// battery is within 0.5 °C of where it started. Missing data never blocks.
bool isCooledDown(ThermalSample baseline, ThermalSample now) {
  final levelOk =
      baseline.level == ThermalLevel.unknown ||
      now.level == ThermalLevel.unknown ||
      now.level.index <= baseline.level.index;
  final b0 = baseline.batteryTempC;
  final b1 = now.batteryTempC;
  final tempOk = b0 == null || b1 == null || b1 <= b0 + 0.5;
  return levelOk && tempOk;
}
