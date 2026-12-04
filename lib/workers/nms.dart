import '../domain/entities/detection.dart';

/// Greedy hard non-maximum suppression.
///
/// Keeps the highest-scoring box and drops any other box whose IoU with a
/// kept one is above [iouThreshold]. With [perClass] (default) boxes of
/// different classes never suppress each other, so a cup in front of a bottle
/// is counted as two objects.
List<Detection> nonMaxSuppression(
  List<Detection> detections, {
  double iouThreshold = 0.5,
  int maxDetections = 100,
  bool perClass = true,
}) {
  if (detections.isEmpty) return const [];
  final sorted = [...detections]..sort((a, b) => b.score.compareTo(a.score));
  final kept = <Detection>[];
  for (final candidate in sorted) {
    var suppressed = false;
    for (final k in kept) {
      if (perClass && k.classId != candidate.classId) continue;
      if (k.box.iou(candidate.box) > iouThreshold) {
        suppressed = true;
        break;
      }
    }
    if (!suppressed) {
      kept.add(candidate);
      if (kept.length >= maxDetections) break;
    }
  }
  return kept;
}
