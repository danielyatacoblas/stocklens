import 'dart:async';

import '../domain/detector.dart';
import '../domain/entities/detection.dart';
import '../domain/entities/frame.dart';

/// Backpressure gate between the camera and the detector.
///
/// The camera produces frames faster than a phone can run the model. Queuing
/// them would grow latency without bound, so only one frame is in flight at a
/// time and any frame that arrives meanwhile is dropped (and counted).
class FramePipeline {
  FramePipeline({
    required Future<DetectionResult> Function(FrameData frame) process,
    required this.onResult,
    required this.onDropped,
    this.onError,
  }) : _process = process; // ignore: prefer_initializing_formals

  final Future<DetectionResult> Function(FrameData frame) _process;
  final void Function(DetectionResult result) onResult;
  final void Function() onDropped;
  final void Function(Object error)? onError;

  bool _inFlight = false;
  bool _closed = false;
  Completer<void>? _idle;

  bool get isBusy => _inFlight;

  /// Returns true when the frame was accepted, false when it was dropped.
  bool submit(FrameData frame) {
    if (_closed) return false;
    if (_inFlight) {
      onDropped();
      return false;
    }
    _inFlight = true;
    _process(frame)
        .then((r) {
          if (!_closed) onResult(r);
        })
        .catchError((Object e) {
          if (!_closed) onError?.call(e);
        })
        .whenComplete(() {
          _inFlight = false;
          _idle?.complete();
          _idle = null;
        });
    return true;
  }

  /// Stops accepting frames and waits for the one in flight, if any.
  Future<void> close() async {
    _closed = true;
    if (_inFlight) {
      _idle ??= Completer<void>();
      await _idle!.future;
    }
  }
}

/// Counts detections per label. [only] restricts counting to those labels;
/// empty means every label counts.
Map<String, int> countByLabel(
  Iterable<Detection> detections, {
  Set<String> only = const {},
}) {
  final counts = <String, int>{};
  for (final d in detections) {
    if (only.isNotEmpty && !only.contains(d.label)) continue;
    counts[d.label] = (counts[d.label] ?? 0) + 1;
  }
  final sorted = counts.entries.toList()
    ..sort((a, b) {
      final c = b.value.compareTo(a.value);
      return c != 0 ? c : a.key.compareTo(b.key);
    });
  return {for (final e in sorted) e.key: e.value};
}
