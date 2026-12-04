import 'dart:async';
import 'dart:isolate';
import 'dart:typed_data';

import '../domain/accelerator.dart';
import '../domain/detector.dart';
import '../domain/entities/detection.dart';
import '../domain/entities/frame.dart';
import 'image_convert.dart';
import 'nms.dart';
import 'output_parser.dart';

/// Everything the worker isolate needs to build its engine.
class WorkerInit {
  const WorkerInit({
    required this.modelBytes,
    required this.labels,
    required this.accelerator,
    required this.normalization,
    required this.iouThreshold,
    required this.maxDetections,
    required this.verifyParity,
  });

  final TransferableTypedData modelBytes;
  final List<String> labels;
  final AcceleratorKind accelerator;
  final Normalization normalization;
  final double iouThreshold;
  final int maxDetections;
  final bool verifyParity;
}

class WorkerInitMessage {
  const WorkerInitMessage(this.replyTo, this.init);

  final SendPort replyTo;
  final WorkerInit init;
}

/// The model as the worker sees it: tensor in, raw outputs out.
class WorkerEngine {
  const WorkerEngine({
    required this.report,
    required this.inputSize,
    required this.infer,
    required this.close,
  });

  final EngineReport report;
  final int inputSize;
  final List<Float32List> Function(Float32List input) infer;
  final void Function() close;
}

/// The full per-frame pipeline: convert -> infer -> decode -> NMS.
/// Pure and synchronous so it can be unit-tested with a fake [WorkerEngine].
DetectionResult processFrame(
  WorkerEngine engine,
  FrameData frame, {
  required double minScore,
  required List<String> labels,
  Normalization normalization = Normalization.signedUnit,
  double iouThreshold = 0.5,
  int maxDetections = 50,
}) {
  final sw = Stopwatch()..start();
  final input = frameToTensor(
    frame,
    size: engine.inputSize,
    norm: normalization,
  );
  final convertUs = sw.elapsedMicroseconds;

  sw.reset();
  final outputs = engine.infer(input.tensor);
  final inferenceUs = sw.elapsedMicroseconds;

  sw.reset();
  final raw = parseDetections(
    outputs,
    inputSize: engine.inputSize,
    minScore: minScore,
    labels: labels,
  );
  final kept =
      nonMaxSuppression(
            raw,
            iouThreshold: iouThreshold,
            maxDetections: maxDetections,
          )
          .map((d) => d.withBox(input.letterbox.toImage(d.box)))
          .where((d) => d.box.area > 0)
          .toList();
  final postUs = sw.elapsedMicroseconds;

  return DetectionResult(
    detections: kept,
    timings: StageTimings(
      convertUs: convertUs,
      inferenceUs: inferenceUs,
      postprocessUs: postUs,
    ),
  );
}

/// Runs inside the worker isolate. [build] creates the engine; any error is
/// reported to the spawner instead of killing the isolate silently.
Future<void> runWorker(
  WorkerInitMessage message,
  WorkerEngine Function(WorkerInit init) build,
) async {
  final init = message.init;
  final port = ReceivePort();
  final WorkerEngine engine;
  try {
    engine = build(init);
  } catch (e) {
    message.replyTo.send({'error': e.toString()});
    port.close();
    return;
  }
  message.replyTo.send({
    'port': port.sendPort,
    'report': engine.report.toMap(),
    'inputSize': engine.inputSize,
  });

  await for (final dynamic msg in port) {
    if (msg is! Map) continue;
    final id = msg['id'] as int;
    final reply = msg['reply'] as SendPort;
    if (msg['op'] == 'close') {
      engine.close();
      reply.send({'id': id});
      port.close();
      break;
    }
    try {
      final result = processFrame(
        engine,
        decodeFrame(msg['frame'] as Map),
        minScore: msg['minScore'] as double,
        labels: init.labels,
        normalization: init.normalization,
        iouThreshold: init.iouThreshold,
        maxDetections: init.maxDetections,
      );
      reply.send({
        'id': id,
        'detections': result.detections.map((d) => d.toMap()).toList(),
        'timings': result.timings.toMap(),
      });
    } catch (e) {
      reply.send({'id': id, 'error': e.toString()});
    }
  }
}

/// UI-isolate side of the worker.
class WorkerClient {
  WorkerClient._(this._isolate, this._send, this.report, this.inputSize) {
    _replies.listen(_onReply);
  }

  final Isolate _isolate;
  final SendPort _send;
  final ReceivePort _replies = ReceivePort();
  final Map<int, Completer<Map<dynamic, dynamic>>> _pending = {};
  final EngineReport report;
  final int inputSize;
  int _nextId = 0;
  bool _closed = false;

  static Future<WorkerClient> spawn(
    void Function(WorkerInitMessage) entry,
    WorkerInit init,
  ) async {
    final boot = ReceivePort();
    final errors = ReceivePort();
    final isolate = await Isolate.spawn(
      entry,
      WorkerInitMessage(boot.sendPort, init),
      onError: errors.sendPort,
      debugName: 'detector-${init.accelerator.name}',
    );
    final first = await Future.any([
      boot.first,
      errors.first.then((e) => {'error': (e as List).first.toString()}),
    ]);
    boot.close();
    errors.close();
    final msg = first as Map;
    if (msg['error'] != null) {
      isolate.kill(priority: Isolate.immediate);
      throw StateError(
        'Engine for ${init.accelerator.name} failed: ${msg['error']}',
      );
    }
    return WorkerClient._(
      isolate,
      msg['port'] as SendPort,
      EngineReport.fromMap(msg['report'] as Map),
      msg['inputSize'] as int,
    );
  }

  void _onReply(dynamic msg) {
    if (msg is! Map) return;
    _pending.remove(msg['id'] as int)?.complete(msg);
  }

  Future<DetectionResult> detect(FrameData frame, double minScore) async {
    if (_closed) throw StateError('Detector closed');
    final id = _nextId++;
    final c = Completer<Map<dynamic, dynamic>>();
    _pending[id] = c;
    _send.send({
      'id': id,
      'reply': _replies.sendPort,
      'op': 'detect',
      'frame': encodeFrame(frame),
      'minScore': minScore,
    });
    final msg = await c.future;
    if (msg['error'] != null) throw StateError(msg['error'] as String);
    return DetectionResult(
      detections: (msg['detections'] as List)
          .map((m) => Detection.fromMap(m as Map))
          .toList(),
      timings: StageTimings.fromMap(msg['timings'] as Map),
    );
  }

  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    final id = _nextId++;
    final c = Completer<Map<dynamic, dynamic>>();
    _pending[id] = c;
    _send.send({'id': id, 'reply': _replies.sendPort, 'op': 'close'});
    await c.future.timeout(
      const Duration(seconds: 3),
      onTimeout: () => const {},
    );
    _replies.close();
    _isolate.kill(priority: Isolate.beforeNextEvent);
  }
}

Map<String, Object> encodeFrame(FrameData f) => {
  'w': f.width,
  'h': f.height,
  'fmt': f.format.index,
  'rot': f.rotationDegrees,
  'planes': [
    for (final p in f.planes)
      {
        'b': TransferableTypedData.fromList([p.bytes]),
        'bpr': p.bytesPerRow,
        'bpp': ?p.bytesPerPixel,
      },
  ],
};

FrameData decodeFrame(Map<dynamic, dynamic> m) => FrameData(
  width: m['w'] as int,
  height: m['h'] as int,
  format: FrameFormat.values[m['fmt'] as int],
  rotationDegrees: m['rot'] as int,
  planes: [
    for (final p in (m['planes'] as List).cast<Map>())
      FramePlane(
        bytes: (p['b'] as TransferableTypedData).materialize().asUint8List(),
        bytesPerRow: p['bpr'] as int,
        bytesPerPixel: p['bpp'] as int?,
      ),
  ],
);
