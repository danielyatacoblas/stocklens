import 'dart:math' as math;
import 'dart:typed_data';

import '../domain/entities/detection.dart';

/// Output layouts of the EfficientDet-Lite family.
enum OutputLayout {
  /// Model ends in TFLite_Detection_PostProcess: boxes [N,4] as
  /// (ymin, xmin, ymax, xmax), classes [N], scores [N], count [1].
  /// This is the MediaPipe / Model Maker export.
  postprocessed,

  /// Raw heads: box deltas [A,4] and class scores [A,C] over the EfficientDet
  /// anchor grid (P3-P7, 9 anchors per cell). Decoding happens here. Scores
  /// may be probabilities (MediaPipe EfficientDet-Lite0 applies the sigmoid
  /// in the graph) or logits; [scoresAreProbabilities] tells them apart.
  rawAnchors,
}

/// Detects which layout a model uses from its output float counts.
/// Returns null when it is neither.
OutputLayout? detectLayout(List<int> outputFloatCounts, int inputSize) {
  if (outputFloatCounts.length == 4) {
    final counts = [...outputFloatCounts]..sort();
    final n = counts[1];
    if (counts[0] == 1 && counts[2] == n && counts[3] == n * 4) {
      return OutputLayout.postprocessed;
    }
  }
  if (outputFloatCounts.length == 2) {
    final a = efficientDetAnchorCount(inputSize);
    if (outputFloatCounts.contains(a * 4)) return OutputLayout.rawAnchors;
  }
  return null;
}

/// Decodes model outputs into detections in model-input space (0..1),
/// before letterbox removal and NMS.
List<Detection> parseDetections(
  List<Float32List> outputs, {
  required int inputSize,
  required double minScore,
  required List<String> labels,
}) {
  final layout = detectLayout(outputs.map((o) => o.length).toList(), inputSize);
  return switch (layout) {
    OutputLayout.postprocessed => _parsePostprocessed(
      outputs,
      minScore,
      labels,
    ),
    OutputLayout.rawAnchors => _parseRaw(outputs, inputSize, minScore, labels),
    null => throw FormatException(
      'Unsupported output layout: ${outputs.map((o) => o.length).toList()}',
    ),
  };
}

String labelFor(List<String> labels, int classId) =>
    classId >= 0 && classId < labels.length && labels[classId].isNotEmpty
    ? labels[classId]
    : 'class $classId';

List<Detection> _parsePostprocessed(
  List<Float32List> outputs,
  double minScore,
  List<String> labels,
) {
  final count = outputs.firstWhere((o) => o.length == 1);
  final n = outputs.map((o) => o.length).where((l) => l != 1).reduce(math.min);
  final boxes = outputs.firstWhere((o) => o.length == n * 4);
  final pair = outputs.where((o) => o.length == n).toList();
  final (classes, scores) = _classesAndScores(pair[0], pair[1]);

  final valid = count[0].isFinite ? count[0].round().clamp(0, n) : n;
  final result = <Detection>[];
  for (var i = 0; i < valid; i++) {
    final score = scores[i];
    if (!(score >= minScore)) continue;
    final classId = classes[i].round();
    final b = i * 4;
    result.add(
      Detection(
        box: BoundingBox(
          boxes[b + 1],
          boxes[b],
          boxes[b + 3],
          boxes[b + 2],
        ).clamp01(),
        classId: classId,
        label: labelFor(labels, classId),
        score: score,
      ),
    );
  }
  return result;
}

/// Tells the class-id tensor from the score tensor. Scores live in [0, 1];
/// class ids are whole numbers and usually > 1. Defaults to the
/// TFLite_Detection_PostProcess order (classes first) when ambiguous.
(Float32List, Float32List) _classesAndScores(Float32List a, Float32List b) {
  bool whole(Float32List x) => x.every((v) => v == v.roundToDouble());
  double maxOf(Float32List x) => x.isEmpty ? 0 : x.reduce(math.max);
  final aWhole = whole(a);
  final bWhole = whole(b);
  if (aWhole && !bWhole) return (a, b);
  if (bWhole && !aWhole) return (b, a);
  if (maxOf(a) > 1 && maxOf(b) <= 1) return (a, b);
  if (maxOf(b) > 1 && maxOf(a) <= 1) return (b, a);
  return (a, b);
}

List<Detection> _parseRaw(
  List<Float32List> outputs,
  int inputSize,
  double minScore,
  List<String> labels,
) {
  final anchors = efficientDetAnchors(inputSize);
  final a = anchors.length ~/ 4;
  final boxes = outputs.firstWhere((o) => o.length == a * 4);
  final logits = outputs.firstWhere((o) => !identical(o, boxes));
  final numClasses = logits.length ~/ a;
  final probabilities = scoresAreProbabilities(logits);
  final minLogit = probabilities
      ? minScore
      : minScore > 0 && minScore < 1
      ? math.log(minScore / (1 - minScore))
      : -double.infinity;

  final result = <Detection>[];
  for (var i = 0; i < a; i++) {
    var best = -double.infinity;
    var bestCls = 0;
    final base = i * numClasses;
    for (var c = 0; c < numClasses; c++) {
      final v = logits[base + c];
      if (v > best) {
        best = v;
        bestCls = c;
      }
    }
    if (best < minLogit) continue;
    final score = probabilities ? best : 1 / (1 + math.exp(-best));
    // RetinaNet/EfficientDet deltas (ty, tx, th, tw) on anchors (cx, cy, w, h).
    final ax = anchors[i * 4];
    final ay = anchors[i * 4 + 1];
    final aw = anchors[i * 4 + 2];
    final ah = anchors[i * 4 + 3];
    final cy = boxes[i * 4] * ah + ay;
    final cx = boxes[i * 4 + 1] * aw + ax;
    final h = math.exp(boxes[i * 4 + 2]) * ah;
    final w = math.exp(boxes[i * 4 + 3]) * aw;
    final box = BoundingBox(
      cx - w / 2,
      cy - h / 2,
      cx + w / 2,
      cy + h / 2,
    ).clamp01();
    if (box.width < 1e-3 || box.height < 1e-3) continue;
    result.add(
      Detection(
        box: box,
        classId: bestCls,
        label: labelFor(labels, bestCls),
        score: score,
      ),
    );
  }
  return result;
}

/// True when class scores are already in [0, 1] (sigmoid inside the model).
/// Logit heads put most anchors far below 0, so a sample of the first
/// values is enough to tell.
bool scoresAreProbabilities(Float32List scores, {int sample = 20000}) {
  final n = math.min(sample, scores.length);
  for (var i = 0; i < n; i++) {
    final v = scores[i];
    if (v < 0 || v > 1) return false;
  }
  return true;
}

int efficientDetAnchorCount(int inputSize) {
  var total = 0;
  for (var level = 3; level <= 7; level++) {
    final f = (inputSize / (1 << level)).ceil();
    total += f * f * 9;
  }
  return total;
}

final Map<int, Float32List> _anchorCache = {};

/// EfficientDet anchor grid: FPN levels P3-P7, 3 scales x 3 aspect ratios,
/// anchor scale 4. Flattened (cx, cy, w, h), normalized to the input size.
Float32List efficientDetAnchors(int inputSize) =>
    _anchorCache.putIfAbsent(inputSize, () {
      const aspectRatios = [1.0, 2.0, 0.5];
      final out = Float32List(efficientDetAnchorCount(inputSize) * 4);
      var o = 0;
      for (var level = 3; level <= 7; level++) {
        final stride = 1 << level;
        final f = (inputSize / stride).ceil();
        final baseSize = 4.0 * stride;
        for (var y = 0; y < f; y++) {
          for (var x = 0; x < f; x++) {
            final cy = (y + 0.5) * stride / inputSize;
            final cx = (x + 0.5) * stride / inputSize;
            for (var s = 0; s < 3; s++) {
              final scale = math.pow(2, s / 3).toDouble();
              for (final aspect in aspectRatios) {
                final sq = math.sqrt(aspect);
                out[o++] = cx;
                out[o++] = cy;
                out[o++] = baseSize * scale * sq / inputSize;
                out[o++] = baseSize * scale / sq / inputSize;
              }
            }
          }
        }
      }
      return out;
    });
