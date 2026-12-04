import 'dart:math' as math;

import '../../domain/accelerator.dart';
import '../../domain/detector.dart';
import '../../domain/device.dart';
import '../../domain/entities/detection.dart';
import '../../domain/entities/frame.dart';

/// Stand-in detector used when the model is not installed (demo mode) and in
/// tests. Returns a fixed shelf of products and *simulated* latencies; the UI
/// labels every number it produces as simulated.
class DemoDetectorFactory implements DetectorFactory {
  DemoDetectorFactory({
    this.ticker,
    this.failing = const {},
    this.narrowed = const {},
    Map<AcceleratorKind, Duration>? latency,
    this.jitter = true,
    this.detections,
  }) : latency =
           latency ??
           const {
             AcceleratorKind.cpu: Duration(milliseconds: 38),
             AcceleratorKind.gpu: Duration(milliseconds: 14),
             AcceleratorKind.npu: Duration(milliseconds: 7),
           };

  /// When set, latency advances this ticker instead of real time (tests).
  final Ticker? ticker;

  /// Accelerators whose engine fails to build, to exercise fallback.
  final Set<AcceleratorKind> failing;

  /// Accelerators the "runtime" silently narrows to CPU.
  final Set<AcceleratorKind> narrowed;
  final Map<AcceleratorKind, Duration> latency;
  final bool jitter;
  final List<Detection>? detections;
  final List<AcceleratorKind> created = [];

  @override
  bool get isRealModel => false;

  @override
  Future<Detector> create(AcceleratorKind accelerator) async {
    if (failing.contains(accelerator)) {
      throw StateError('${accelerator.name} engine unavailable (simulated)');
    }
    created.add(accelerator);
    return DemoDetector(
      report: EngineReport(
        requested: accelerator,
        effective: narrowed.contains(accelerator)
            ? {AcceleratorKind.cpu}
            : {
                accelerator,
                if (accelerator != AcceleratorKind.cpu) AcceleratorKind.cpu,
              },
        fullyAccelerated: accelerator == AcceleratorKind.cpu,
        parityDeviation: accelerator == AcceleratorKind.cpu ? null : 0.0012,
        parityAgrees: accelerator == AcceleratorKind.cpu ? null : true,
        note: 'demo: simulated engine',
      ),
      latency: latency[accelerator] ?? const Duration(milliseconds: 30),
      ticker: ticker,
      jitter: jitter,
      detections: detections ?? demoShelf,
    );
  }
}

class DemoDetector implements Detector {
  DemoDetector({
    required this.report,
    required this.latency,
    required this.detections,
    this.ticker,
    this.jitter = true,
  });

  @override
  final EngineReport report;
  final Duration latency;
  final List<Detection> detections;
  final Ticker? ticker;
  final bool jitter;
  final _rng = math.Random(7);
  int _frame = 0;
  bool disposed = false;

  @override
  List<String> get labels => cocoDemoLabels;

  @override
  Future<DetectionResult> detect(
    FrameData frame, {
    double minScore = 0.4,
  }) async {
    if (disposed) throw StateError('disposed');
    _frame++;
    final factor = jitter ? 0.85 + _rng.nextDouble() * 0.35 : 1.0;
    final us = (latency.inMicroseconds * factor).round();
    final d = Duration(microseconds: us);
    final t = ticker;
    if (t != null) {
      await t.wait(d);
    } else {
      await Future<void>.delayed(d);
    }
    final wobble = jitter ? math.sin(_frame / 6) * 0.004 : 0.0;
    return DetectionResult(
      detections: [
        for (final x in detections)
          if (x.score >= minScore)
            x.withBox(
              BoundingBox(
                x.box.left + wobble,
                x.box.top,
                x.box.right + wobble,
                x.box.bottom,
              ),
            ),
      ],
      timings: StageTimings(
        convertUs: (us * 0.18).round(),
        inferenceUs: (us * 0.74).round(),
        postprocessUs: (us * 0.08).round(),
      ),
    );
  }

  @override
  Future<void> dispose() async => disposed = true;
}

const cocoDemoLabels = ['bottle', 'cup', 'bowl', 'wine glass'];

/// Two shelves: five bottles on top, three cups and a bowl below.
const demoShelf = <Detection>[
  Detection(
    box: BoundingBox(0.06, 0.12, 0.20, 0.42),
    classId: 0,
    label: 'bottle',
    score: 0.91,
  ),
  Detection(
    box: BoundingBox(0.24, 0.10, 0.38, 0.42),
    classId: 0,
    label: 'bottle',
    score: 0.88,
  ),
  Detection(
    box: BoundingBox(0.42, 0.14, 0.56, 0.42),
    classId: 0,
    label: 'bottle',
    score: 0.84,
  ),
  Detection(
    box: BoundingBox(0.60, 0.11, 0.74, 0.42),
    classId: 0,
    label: 'bottle',
    score: 0.79,
  ),
  Detection(
    box: BoundingBox(0.78, 0.13, 0.93, 0.42),
    classId: 0,
    label: 'bottle',
    score: 0.62,
  ),
  Detection(
    box: BoundingBox(0.08, 0.60, 0.26, 0.80),
    classId: 1,
    label: 'cup',
    score: 0.86,
  ),
  Detection(
    box: BoundingBox(0.32, 0.61, 0.50, 0.80),
    classId: 1,
    label: 'cup',
    score: 0.81,
  ),
  Detection(
    box: BoundingBox(0.56, 0.60, 0.72, 0.80),
    classId: 1,
    label: 'cup',
    score: 0.57,
  ),
  Detection(
    box: BoundingBox(0.76, 0.66, 0.96, 0.80),
    classId: 2,
    label: 'bowl',
    score: 0.73,
  ),
];
