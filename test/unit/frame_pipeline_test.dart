import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:stocklens_bench/application/frame_pipeline.dart';
import 'package:stocklens_bench/domain/detector.dart';
import 'package:stocklens_bench/domain/entities/detection.dart';
import 'package:stocklens_bench/domain/entities/frame.dart';

const zero = StageTimings(convertUs: 0, inferenceUs: 0, postprocessUs: 0);

void main() {
  final frame = FrameData.rgb(1, 1, (x, y) => (0, 0, 0));

  test('drops frames while one is in flight, accepts again after', () async {
    final pending = <Completer<DetectionResult>>[];
    var results = 0;
    var dropped = 0;
    final p = FramePipeline(
      process: (_) {
        final c = Completer<DetectionResult>();
        pending.add(c);
        return c.future;
      },
      onResult: (_) => results++,
      onDropped: () => dropped++,
    );

    expect(p.submit(frame), isTrue);
    expect(p.submit(frame), isFalse);
    expect(p.submit(frame), isFalse);
    expect(dropped, 2);
    expect(pending, hasLength(1));

    pending.single.complete(
      const DetectionResult(detections: [], timings: zero),
    );
    await Future<void>.delayed(Duration.zero);
    expect(results, 1);
    expect(p.isBusy, isFalse);
    expect(p.submit(frame), isTrue);
    expect(pending, hasLength(2));
  });

  test('errors are reported and free the slot', () async {
    Object? error;
    final p = FramePipeline(
      process: (_) => Future.error(StateError('boom')),
      onResult: (_) {},
      onDropped: () {},
      onError: (e) => error = e,
    );
    p.submit(frame);
    await Future<void>.delayed(Duration.zero);
    expect(error, isA<StateError>());
    expect(p.isBusy, isFalse);
  });

  test('close waits for the frame in flight and rejects new ones', () async {
    final c = Completer<DetectionResult>();
    var results = 0;
    final p = FramePipeline(
      process: (_) => c.future,
      onResult: (_) => results++,
      onDropped: () {},
    );
    p.submit(frame);
    var closed = false;
    final closing = p.close().then((_) => closed = true);
    await Future<void>.delayed(Duration.zero);
    expect(closed, isFalse);
    c.complete(const DetectionResult(detections: [], timings: zero));
    await closing;
    expect(closed, isTrue);
    expect(results, 0, reason: 'results after close are discarded');
    expect(p.submit(frame), isFalse);
  });

  group('countByLabel', () {
    Detection d(String label) => Detection(
      box: const BoundingBox(0, 0, 1, 1),
      classId: 0,
      label: label,
      score: 1,
    );

    test('counts per label, most frequent first', () {
      final c = countByLabel([
        d('cup'),
        d('bottle'),
        d('bottle'),
        d('bowl'),
        d('cup'),
        d('bottle'),
      ]);
      expect(c, {'bottle': 3, 'cup': 2, 'bowl': 1});
      expect(c.keys.first, 'bottle');
    });

    test('filter keeps only chosen labels', () {
      expect(countByLabel([d('cup'), d('person'), d('cup')], only: {'cup'}), {
        'cup': 2,
      });
    });

    test('ties sorted by name', () {
      expect(countByLabel([d('cup'), d('bowl')]).keys, ['bowl', 'cup']);
    });
  });
}
