import 'dart:math' as math;

/// Axis-aligned box in normalized coordinates (0..1) of the upright image.
class BoundingBox {
  const BoundingBox(this.left, this.top, this.right, this.bottom);

  final double left;
  final double top;
  final double right;
  final double bottom;

  double get width => math.max(0, right - left);
  double get height => math.max(0, bottom - top);
  double get area => width * height;

  /// Intersection over union with [other]. 0 when they do not overlap.
  double iou(BoundingBox other) {
    final ix = math.max(
      0.0,
      math.min(right, other.right) - math.max(left, other.left),
    );
    final iy = math.max(
      0.0,
      math.min(bottom, other.bottom) - math.max(top, other.top),
    );
    final inter = ix * iy;
    final union = area + other.area - inter;
    return union <= 0 ? 0 : inter / union;
  }

  BoundingBox clamp01() => BoundingBox(
    left.clamp(0.0, 1.0),
    top.clamp(0.0, 1.0),
    right.clamp(0.0, 1.0),
    bottom.clamp(0.0, 1.0),
  );

  List<double> toList() => [left, top, right, bottom];

  static BoundingBox fromList(List<dynamic> v) => BoundingBox(
    (v[0] as num).toDouble(),
    (v[1] as num).toDouble(),
    (v[2] as num).toDouble(),
    (v[3] as num).toDouble(),
  );

  @override
  bool operator ==(Object other) =>
      other is BoundingBox &&
      other.left == left &&
      other.top == top &&
      other.right == right &&
      other.bottom == bottom;

  @override
  int get hashCode => Object.hash(left, top, right, bottom);

  @override
  String toString() =>
      'BoundingBox(${left.toStringAsFixed(3)}, ${top.toStringAsFixed(3)}, '
      '${right.toStringAsFixed(3)}, ${bottom.toStringAsFixed(3)})';
}

/// One detected object.
class Detection {
  const Detection({
    required this.box,
    required this.classId,
    required this.label,
    required this.score,
  });

  final BoundingBox box;
  final int classId;
  final String label;
  final double score;

  Detection withLabel(String newLabel) =>
      Detection(box: box, classId: classId, label: newLabel, score: score);

  Detection withBox(BoundingBox newBox) =>
      Detection(box: newBox, classId: classId, label: label, score: score);

  Map<String, Object> toMap() => {
    'box': box.toList(),
    'classId': classId,
    'label': label,
    'score': score,
  };

  static Detection fromMap(Map<dynamic, dynamic> m) => Detection(
    box: BoundingBox.fromList(m['box'] as List<dynamic>),
    classId: m['classId'] as int,
    label: m['label'] as String,
    score: (m['score'] as num).toDouble(),
  );

  @override
  String toString() =>
      'Detection($label#$classId ${score.toStringAsFixed(2)} $box)';
}
