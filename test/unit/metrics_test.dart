import 'package:flutter_test/flutter_test.dart';
import 'package:stocklens_bench/application/metrics_aggregator.dart';
import 'package:stocklens_bench/domain/detector.dart';

StageTimings ms(int convert, int infer, int post) => StageTimings(
  convertUs: convert * 1000,
  inferenceUs: infer * 1000,
  postprocessUs: post * 1000,
);

void main() {
  group('percentile (linear interpolation, numpy default)', () {
    test('known values', () {
      expect(percentile([1, 2, 3, 4], 50), 2.5);
      expect(percentile([1, 2, 3, 4], 95), closeTo(3.85, 1e-9));
      expect(percentile([1, 2, 3, 4], 0), 1);
      expect(percentile([1, 2, 3, 4], 100), 4);
    });

    test('order does not matter', () {
      expect(percentile([9, 1, 5], 50), 5);
    });

    test('edge cases', () {
      expect(percentile([], 50), 0);
      expect(percentile([7], 95), 7);
    });

    test('p95 of 1..100', () {
      final v = [for (var i = 1; i <= 100; i++) i];
      expect(percentile(v, 95), closeTo(95.05, 1e-9));
      expect(percentile(v, 50), 50.5);
    });
  });

  test('latencyStatsUs converts to ms', () {
    final s = latencyStatsUs([10000, 20000, 30000]);
    expect(s.count, 3);
    expect(s.p50Ms, 20);
    expect(s.meanMs, 20);
  });

  group('RingBuffer', () {
    test('keeps the last N in insertion order', () {
      final r = RingBuffer(3);
      for (final v in [1, 2, 3, 4, 5]) {
        r.add(v);
      }
      expect(r.toList(), [3, 4, 5]);
      expect(r.length, 3);
      r.clear();
      expect(r.toList(), isEmpty);
    });
  });

  group('MetricsAggregator', () {
    test('fps counts results in the last second', () {
      final m = MetricsAggregator();
      for (var i = 0; i < 30; i++) {
        m.addResult(
          ms(2, 10, 1),
          Duration(milliseconds: i * 50),
        ); // 20 fps for 1.5 s
      }
      final s = m.snapshot(const Duration(milliseconds: 1450));
      expect(s.fps, closeTo(21, 1)); // results at 450..1450 ms
      expect(s.total.p50Ms, 13);
      expect(s.inference.p50Ms, 10);
      expect(s.convertMeanMs, 2);
      expect(s.processed, 30);
    });

    test('fps decays to 0 when results stop', () {
      final m = MetricsAggregator()..addResult(ms(1, 1, 1), Duration.zero);
      expect(m.snapshot(const Duration(seconds: 5)).fps, 0);
    });

    test('dropped frames and drop rate', () {
      final m = MetricsAggregator();
      m.addResult(ms(1, 1, 1), Duration.zero);
      m.addDropped();
      m.addDropped();
      m.addDropped();
      final s = m.snapshot(Duration.zero);
      expect(s.dropped, 3);
      expect(s.dropRate, 0.75);
      m.reset();
      expect(m.snapshot(Duration.zero).processed, 0);
    });

    test('window bounds memory and percentiles', () {
      final m = MetricsAggregator(window: 10);
      for (var i = 0; i < 100; i++) {
        m.addResult(ms(0, i, 0), Duration.zero);
      }
      expect(m.snapshot(Duration.zero).inference.count, 10);
      expect(m.snapshot(Duration.zero).inference.p50Ms, 94.5);
    });
  });
}
