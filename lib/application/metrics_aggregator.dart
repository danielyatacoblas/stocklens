import 'dart:collection';
import 'dart:typed_data';

import '../domain/detector.dart';
import '../domain/entities/benchmark_run.dart';

/// Percentile with linear interpolation between closest ranks (the numpy
/// default). [p] in 0..100. Returns 0 for an empty list.
double percentile(List<num> values, double p) {
  if (values.isEmpty) return 0;
  final sorted = values.map((v) => v.toDouble()).toList()..sort();
  if (sorted.length == 1) return sorted.first;
  final rank = (p.clamp(0, 100) / 100) * (sorted.length - 1);
  final lo = rank.floor();
  final hi = rank.ceil();
  if (lo == hi) return sorted[lo];
  return sorted[lo] + (sorted[hi] - sorted[lo]) * (rank - lo);
}

LatencyStats latencyStatsUs(List<num> microseconds) {
  if (microseconds.isEmpty) return LatencyStats.empty;
  final mean =
      microseconds.fold<double>(0, (a, b) => a + b) / microseconds.length;
  return LatencyStats(
    count: microseconds.length,
    p50Ms: percentile(microseconds, 50) / 1000,
    p95Ms: percentile(microseconds, 95) / 1000,
    meanMs: mean / 1000,
  );
}

/// Fixed-size circular buffer of integer samples.
class RingBuffer {
  RingBuffer(this.capacity) : _data = Int64List(capacity);

  final int capacity;
  final Int64List _data;
  int _next = 0;
  int _length = 0;

  int get length => _length;

  void add(int v) {
    _data[_next] = v;
    _next = (_next + 1) % capacity;
    if (_length < capacity) _length++;
  }

  List<int> toList() {
    final start = (_next - _length + capacity) % capacity;
    return List.generate(_length, (i) => _data[(start + i) % capacity]);
  }

  void clear() {
    _next = 0;
    _length = 0;
  }
}

class MetricsSnapshot {
  const MetricsSnapshot({
    required this.fps,
    required this.total,
    required this.inference,
    required this.convertMeanMs,
    required this.postprocessMeanMs,
    required this.processed,
    required this.dropped,
  });

  static const empty = MetricsSnapshot(
    fps: 0,
    total: LatencyStats.empty,
    inference: LatencyStats.empty,
    convertMeanMs: 0,
    postprocessMeanMs: 0,
    processed: 0,
    dropped: 0,
  );

  /// Results per second over the last second.
  final double fps;
  final LatencyStats total;
  final LatencyStats inference;
  final double convertMeanMs;
  final double postprocessMeanMs;
  final int processed;

  /// Frames discarded by backpressure because one was still in flight.
  final int dropped;

  double get dropRate =>
      processed + dropped == 0 ? 0 : dropped / (processed + dropped);
}

/// Collects per-frame timings for the live overlay.
class MetricsAggregator {
  MetricsAggregator({
    this.window = 120,
    this.fpsWindow = const Duration(seconds: 1),
  }) : _total = RingBuffer(window),
       _inference = RingBuffer(window),
       _convert = RingBuffer(window),
       _post = RingBuffer(window);

  final int window;
  final Duration fpsWindow;
  final RingBuffer _total;
  final RingBuffer _inference;
  final RingBuffer _convert;
  final RingBuffer _post;
  final Queue<Duration> _resultTimes = Queue();
  int _processed = 0;
  int _dropped = 0;

  void addResult(StageTimings t, Duration at) {
    _total.add(t.totalUs);
    _inference.add(t.inferenceUs);
    _convert.add(t.convertUs);
    _post.add(t.postprocessUs);
    _processed++;
    _resultTimes.addLast(at);
    _trim(at);
  }

  void addDropped() => _dropped++;

  void _trim(Duration now) {
    while (_resultTimes.isNotEmpty && now - _resultTimes.first > fpsWindow) {
      _resultTimes.removeFirst();
    }
  }

  MetricsSnapshot snapshot(Duration now) {
    _trim(now);
    double mean(RingBuffer b) {
      final l = b.toList();
      return l.isEmpty ? 0 : l.reduce((a, c) => a + c) / l.length / 1000;
    }

    return MetricsSnapshot(
      fps: _resultTimes.length * 1000000 / fpsWindow.inMicroseconds,
      total: latencyStatsUs(_total.toList()),
      inference: latencyStatsUs(_inference.toList()),
      convertMeanMs: mean(_convert),
      postprocessMeanMs: mean(_post),
      processed: _processed,
      dropped: _dropped,
    );
  }

  void reset() {
    _total.clear();
    _inference.clear();
    _convert.clear();
    _post.clear();
    _resultTimes.clear();
    _processed = 0;
    _dropped = 0;
  }
}
