import 'package:flutter_test/flutter_test.dart';
import 'package:stocklens_bench/domain/entities/detection.dart';
import 'package:stocklens_bench/workers/nms.dart';

Detection det(
  double l,
  double t,
  double r,
  double b, {
  int cls = 0,
  double score = 0.9,
}) => Detection(
  box: BoundingBox(l, t, r, b),
  classId: cls,
  label: 'c$cls',
  score: score,
);

void main() {
  group('BoundingBox.iou', () {
    test('identical boxes = 1', () {
      const b = BoundingBox(0.1, 0.1, 0.5, 0.5);
      expect(b.iou(b), closeTo(1, 1e-9));
    });

    test('disjoint boxes = 0', () {
      expect(
        const BoundingBox(
          0,
          0,
          0.2,
          0.2,
        ).iou(const BoundingBox(0.5, 0.5, 0.7, 0.7)),
        0,
      );
    });

    test('half overlap', () {
      // Two 0.2 x 0.2 boxes overlapping 0.1 x 0.2 -> 0.02 / (0.04 + 0.04 - 0.02).
      final iou = const BoundingBox(
        0,
        0,
        0.2,
        0.2,
      ).iou(const BoundingBox(0.1, 0, 0.3, 0.2));
      expect(iou, closeTo(1 / 3, 1e-9));
    });

    test('degenerate box has no area and no overlap', () {
      expect(const BoundingBox(0.3, 0.3, 0.3, 0.6).area, 0);
      expect(
        const BoundingBox(
          0.3,
          0.3,
          0.3,
          0.6,
        ).iou(const BoundingBox(0, 0, 1, 1)),
        0,
      );
    });
  });

  group('nonMaxSuppression', () {
    test('keeps highest score of overlapping same-class boxes', () {
      final out = nonMaxSuppression([
        det(0.1, 0.1, 0.5, 0.5, score: 0.6),
        det(0.12, 0.1, 0.52, 0.5, score: 0.95),
        det(0.6, 0.6, 0.9, 0.9, score: 0.7),
      ]);
      expect(out.map((d) => d.score), [0.95, 0.7]);
    });

    test('different classes do not suppress each other by default', () {
      final out = nonMaxSuppression([
        det(0.1, 0.1, 0.5, 0.5, cls: 0),
        det(0.1, 0.1, 0.5, 0.5, cls: 1, score: 0.8),
      ]);
      expect(out, hasLength(2));
    });

    test('class-agnostic mode suppresses across classes', () {
      final out = nonMaxSuppression([
        det(0.1, 0.1, 0.5, 0.5, cls: 0),
        det(0.1, 0.1, 0.5, 0.5, cls: 1, score: 0.8),
      ], perClass: false);
      expect(out, hasLength(1));
      expect(out.single.classId, 0);
    });

    test('threshold is exclusive: IoU equal to threshold is kept', () {
      final out = nonMaxSuppression([
        det(0, 0, 0.2, 0.2),
        det(0.1, 0, 0.3, 0.2, score: 0.5),
      ], iouThreshold: 1 / 3 + 1e-9);
      expect(out, hasLength(2));
    });

    test('maxDetections caps the result', () {
      final many = [
        for (var i = 0; i < 10; i++)
          det(i / 10, 0, i / 10 + 0.05, 0.05, score: 1 - i / 100),
      ];
      expect(nonMaxSuppression(many, maxDetections: 3), hasLength(3));
    });

    test('empty input', () => expect(nonMaxSuppression(const []), isEmpty));
  });
}
