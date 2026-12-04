import 'dart:isolate';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:stocklens_bench/domain/accelerator.dart';
import 'package:stocklens_bench/domain/detector.dart';
import 'package:stocklens_bench/domain/entities/frame.dart';
import 'package:stocklens_bench/workers/detection_worker.dart';
import 'package:stocklens_bench/workers/image_convert.dart';

/// Engine returning fixed postprocessed outputs: two overlapping bottles and
/// one cup, in model-input space.
WorkerEngine fakeEngine({int size = 8}) => WorkerEngine(
  report: const EngineReport(
    requested: AcceleratorKind.cpu,
    effective: {AcceleratorKind.cpu},
  ),
  inputSize: size,
  infer: (input) {
    return [
      // (ymin, xmin, ymax, xmax)
      Float32List.fromList([
        0.25,
        0.1,
        0.5,
        0.3,
        0.25,
        0.11,
        0.5,
        0.31,
        0.5,
        0.6,
        0.75,
        0.9,
      ]),
      Float32List.fromList([1, 1, 2]),
      Float32List.fromList([0.9, 0.8, 0.7]),
      Float32List.fromList([3]),
    ];
  },
  close: () {},
);

void main() {
  test('processFrame: decode, NMS, then undo letterbox', () {
    // 8x4 wide frame -> letterboxed into 8x8 with 2 px bars top and bottom.
    final frame = FrameData.rgb(8, 4, (x, y) => (100, 100, 100));
    final r = processFrame(
      fakeEngine(),
      frame,
      minScore: 0.5,
      labels: const ['person', 'bottle', 'cup'],
    );
    expect(r.detections.map((d) => d.label), ['bottle', 'cup']);
    final bottle = r.detections.first;
    // Model y 0.25..0.5 maps to image y 0..0.5 once the 0.25 top bar is removed.
    expect(bottle.box.top, closeTo(0, 1e-6));
    expect(bottle.box.bottom, closeTo(0.5, 1e-6));
    expect(bottle.box.left, closeTo(0.1, 1e-6));
    expect(r.timings.totalUs, greaterThanOrEqualTo(0));
  });

  test('minScore filters before NMS', () {
    final frame = FrameData.rgb(8, 8, (x, y) => (0, 0, 0));
    final r = processFrame(
      fakeEngine(),
      frame,
      minScore: 0.85,
      labels: const ['person', 'bottle', 'cup'],
    );
    expect(r.detections, hasLength(1));
  });

  test('encode/decode frame keeps every plane', () {
    final f = FrameData(
      width: 2,
      height: 2,
      format: FrameFormat.yuv420,
      rotationDegrees: 90,
      planes: [
        FramePlane(
          bytes: Uint8List.fromList([1, 2, 3, 4]),
          bytesPerRow: 2,
          bytesPerPixel: 1,
        ),
        FramePlane(
          bytes: Uint8List.fromList([5]),
          bytesPerRow: 1,
          bytesPerPixel: 1,
        ),
        FramePlane(bytes: Uint8List.fromList([6]), bytesPerRow: 1),
      ],
    );
    final back = decodeFrame(encodeFrame(f));
    expect(back.format, FrameFormat.yuv420);
    expect(back.rotationDegrees, 90);
    expect(back.planes[0].bytes, [1, 2, 3, 4]);
    expect(back.planes[2].bytesPerPixel, isNull);
  });

  test('WorkerClient runs the pipeline in a real isolate', () async {
    final client = await WorkerClient.spawn(
      _fakeWorkerMain,
      WorkerInit(
        modelBytes: TransferableTypedData.fromList([Uint8List(0)]),
        labels: const ['person', 'bottle', 'cup'],
        accelerator: AcceleratorKind.cpu,
        normalization: Normalization.signedUnit,
        iouThreshold: 0.5,
        maxDetections: 10,
        verifyParity: false,
      ),
    );
    expect(client.inputSize, 8);
    expect(client.report.active, AcceleratorKind.cpu);
    final r = await client.detect(
      FrameData.rgb(8, 8, (x, y) => (0, 0, 0)),
      0.5,
    );
    expect(r.detections.map((d) => d.label), ['bottle', 'cup']);
    await client.close();
    await expectLater(
      client.detect(FrameData.rgb(1, 1, (x, y) => (0, 0, 0)), 0.5),
      throwsStateError,
    );
  });

  test('engine build errors surface on spawn', () async {
    await expectLater(
      WorkerClient.spawn(
        _failingWorkerMain,
        WorkerInit(
          modelBytes: TransferableTypedData.fromList([Uint8List(0)]),
          labels: const [],
          accelerator: AcceleratorKind.gpu,
          normalization: Normalization.unit,
          iouThreshold: 0.5,
          maxDetections: 10,
          verifyParity: false,
        ),
      ),
      throwsA(
        isA<StateError>().having(
          (e) => e.message,
          'message',
          contains('no GPU here'),
        ),
      ),
    );
  });
}

void _fakeWorkerMain(WorkerInitMessage m) => runWorker(m, (_) => fakeEngine());

void _failingWorkerMain(WorkerInitMessage m) =>
    runWorker(m, (_) => throw UnsupportedError('no GPU here'));
