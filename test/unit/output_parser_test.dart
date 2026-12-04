import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:stocklens_bench/workers/output_parser.dart';

Float32List f(List<double> v) => Float32List.fromList(v);

void main() {
  const labels = ['person', 'bicycle', 'bottle'];

  group('detectLayout', () {
    test('postprocessed: [N*4, N, N, 1] in any order', () {
      expect(detectLayout([100, 25, 25, 1], 320), OutputLayout.postprocessed);
      expect(detectLayout([1, 25, 100, 25], 320), OutputLayout.postprocessed);
    });

    test('raw anchors for 320 input', () {
      expect(efficientDetAnchorCount(320), 19206);
      expect(
        detectLayout([19206 * 4, 19206 * 90], 320),
        OutputLayout.rawAnchors,
      );
    });

    test('unknown layout', () {
      expect(detectLayout([10, 20, 30], 320), isNull);
      expect(
        () => parseDetections(
          [
            f([1, 2, 3]),
          ],
          inputSize: 320,
          minScore: 0.5,
          labels: labels,
        ),
        throwsFormatException,
      );
    });
  });

  group('postprocessed', () {
    // Two detections, (ymin, xmin, ymax, xmax).
    final boxes = f([0.1, 0.2, 0.5, 0.4, 0.6, 0.6, 0.9, 0.9]);
    final classes = f([2, 0]);
    final scores = f([0.9, 0.3]);

    test(
      'decodes boxes as (left, top, right, bottom) and applies minScore',
      () {
        final out = parseDetections(
          [
            boxes,
            classes,
            scores,
            f([2]),
          ],
          inputSize: 320,
          minScore: 0.5,
          labels: labels,
        );
        expect(out, hasLength(1));
        final d = out.single;
        expect(d.label, 'bottle');
        expect(d.score, closeTo(0.9, 1e-6));
        expect(d.box.left, closeTo(0.2, 1e-6));
        expect(d.box.top, closeTo(0.1, 1e-6));
        expect(d.box.right, closeTo(0.4, 1e-6));
        expect(d.box.bottom, closeTo(0.5, 1e-6));
      },
    );

    test('tells scores from classes when the output order differs', () {
      final out = parseDetections(
        [
          f([2]),
          scores,
          boxes,
          classes,
        ],
        inputSize: 320,
        minScore: 0.2,
        labels: labels,
      );
      expect(out.map((d) => d.label), ['bottle', 'person']);
    });

    test('respects the detection count', () {
      final out = parseDetections(
        [
          boxes,
          classes,
          scores,
          f([1]),
        ],
        inputSize: 320,
        minScore: 0.1,
        labels: labels,
      );
      expect(out, hasLength(1));
    });

    test('unknown class id gets a generic label', () {
      final out = parseDetections(
        [
          boxes,
          f([7, 0]),
          scores,
          f([1]),
        ],
        inputSize: 320,
        minScore: 0.1,
        labels: labels,
      );
      expect(out.single.label, 'class 7');
    });
  });

  group('raw anchors', () {
    test('zero deltas on a confident anchor return the anchor box', () {
      const size = 64; // small grid keeps the test fast
      final a = efficientDetAnchorCount(size);
      const numClasses = 3;
      final anchors = efficientDetAnchors(size);
      final boxes = Float32List(a * 4); // all-zero deltas
      final logits = Float32List(a * numClasses)
        ..fillRange(0, a * numClasses, -10);
      // P3 (8x8 cells at 64 px), cell (4, 4), first anchor: 32 px square,
      // centred at (36, 36) px, fully inside the image.
      const i = (4 * 8 + 4) * 9;
      logits[i * numClasses + 2] = 3; // sigmoid(3) ~ 0.95, class "bottle"
      final out = parseDetections(
        [boxes, logits],
        inputSize: size,
        minScore: 0.5,
        labels: labels,
      );
      expect(out, hasLength(1));
      final d = out.single;
      expect(d.label, 'bottle');
      expect(d.score, closeTo(1 / (1 + math.exp(-3)), 1e-6));
      expect(anchors[i * 4], closeTo(36 / 64, 1e-6));
      expect(d.box.left, closeTo(20 / 64, 1e-6));
      expect(d.box.top, closeTo(20 / 64, 1e-6));
      expect(d.box.right, closeTo(52 / 64, 1e-6));
      expect(d.box.bottom, closeTo(52 / 64, 1e-6));
    });

    test('probability scores (sigmoid in the model) are used as-is', () {
      const size = 64;
      final a = efficientDetAnchorCount(size);
      final scores = Float32List(a * 3); // all 0.0, like MediaPipe Lite0
      const i = (4 * 8 + 4) * 9;
      scores[i * 3 + 1] = 0.8;
      final out = parseDetections(
        [Float32List(a * 4), scores],
        inputSize: size,
        minScore: 0.5,
        labels: labels,
      );
      expect(out, hasLength(1), reason: 'zeros must not become 0.5');
      expect(out.single.score, closeTo(0.8, 1e-6));
      expect(out.single.label, 'bicycle');
    });

    test('scoresAreProbabilities', () {
      expect(scoresAreProbabilities(Float32List.fromList([0, 0.2, 1])), isTrue);
      expect(
        scoresAreProbabilities(Float32List.fromList([0.1, -4.2])),
        isFalse,
      );
      expect(scoresAreProbabilities(Float32List.fromList([3.5])), isFalse);
    });

    test('anchor grid has 9 anchors per cell over P3-P7', () {
      final anchors = efficientDetAnchors(320);
      expect(anchors.length, 19206 * 4);
      // First anchor: P3 cell (0,0), centre (4/320, 4/320), 32 px square.
      expect(anchors[0], closeTo(4 / 320, 1e-6));
      expect(anchors[2], closeTo(32 / 320, 1e-6));
    });
  });
}
