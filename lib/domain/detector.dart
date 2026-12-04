import 'accelerator.dart';
import 'entities/detection.dart';
import 'entities/frame.dart';

/// Per-stage timings of one processed frame, in microseconds.
class StageTimings {
  const StageTimings({
    required this.convertUs,
    required this.inferenceUs,
    required this.postprocessUs,
  });

  /// YUV/BGRA -> tensor (resize, rotate, normalize).
  final int convertUs;

  /// Model execution only.
  final int inferenceUs;

  /// Output decoding + NMS.
  final int postprocessUs;

  int get totalUs => convertUs + inferenceUs + postprocessUs;

  Map<String, int> toMap() => {
    'convertUs': convertUs,
    'inferenceUs': inferenceUs,
    'postprocessUs': postprocessUs,
  };

  static StageTimings fromMap(Map<dynamic, dynamic> m) => StageTimings(
    convertUs: m['convertUs'] as int,
    inferenceUs: m['inferenceUs'] as int,
    postprocessUs: m['postprocessUs'] as int,
  );
}

class DetectionResult {
  const DetectionResult({required this.detections, required this.timings});

  final List<Detection> detections;
  final StageTimings timings;
}

/// What the engine reports after it was built. The UI shows this, not what
/// the user asked for.
class EngineReport {
  const EngineReport({
    required this.requested,
    required this.effective,
    this.fullyAccelerated = true,
    this.parityDeviation,
    this.parityAgrees,
    this.note,
  });

  /// Accelerator the engine was asked to use.
  final AcceleratorKind requested;

  /// Accelerators the runtime actually compiled for, e.g. {gpu, cpu} when some
  /// operations were placed on the CPU.
  final Set<AcceleratorKind> effective;

  /// False when part of the graph runs on the CPU.
  final bool fullyAccelerated;

  /// Relative deviation of the accelerator output vs a CPU reference
  /// (0.01 = 1 % of the output range). Null when not measured.
  final double? parityDeviation;

  /// Whether [parityDeviation] is inside the tolerance. Null when not measured.
  final bool? parityAgrees;

  final String? note;

  /// The accelerator doing the real work: the requested one when present in
  /// [effective], otherwise CPU.
  AcceleratorKind get active =>
      effective.contains(requested) ? requested : AcceleratorKind.cpu;

  bool get narrowedToCpu => !effective.contains(requested);

  Map<String, Object?> toMap() => {
    'requested': requested.name,
    'effective': effective.map((e) => e.name).toList(),
    'fullyAccelerated': fullyAccelerated,
    'parityDeviation': parityDeviation,
    'parityAgrees': parityAgrees,
    'note': note,
  };

  static EngineReport fromMap(Map<dynamic, dynamic> m) => EngineReport(
    requested: AcceleratorKind.values.byName(m['requested'] as String),
    effective: (m['effective'] as List<dynamic>)
        .map((e) => AcceleratorKind.values.byName(e as String))
        .toSet(),
    fullyAccelerated: m['fullyAccelerated'] as bool? ?? true,
    parityDeviation: (m['parityDeviation'] as num?)?.toDouble(),
    parityAgrees: m['parityAgrees'] as bool?,
    note: m['note'] as String?,
  );
}

/// Object detector bound to one accelerator. The engine (LiteRT today, ONNX
/// Runtime maybe in v2) stays behind this interface so the UI never changes.
abstract interface class Detector {
  EngineReport get report;

  /// Label list of the model, index = class id.
  List<String> get labels;

  Future<DetectionResult> detect(FrameData frame, {double minScore = 0.4});

  Future<void> dispose();
}

/// Builds a [Detector] for one accelerator. Throws when it cannot.
abstract interface class DetectorFactory {
  /// True when the factory runs a real model (false for the demo detector).
  bool get isRealModel;

  Future<Detector> create(AcceleratorKind accelerator);
}
