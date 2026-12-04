// Runs the real EfficientDet-Lite0 on the host CPU when the model has been
// fetched (dart run tool/fetch_models.dart --yes). Skipped otherwise, so the
// suite stays green without downloads.
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_litert/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stocklens_bench/domain/accelerator.dart';
import 'package:stocklens_bench/domain/detector.dart';
import 'package:stocklens_bench/infrastructure/fake/still_frame_source.dart';
import 'package:stocklens_bench/workers/detection_worker.dart';
import 'package:stocklens_bench/workers/output_parser.dart';

const _model = 'assets/models/efficientdet_lite0.tflite';
const _labels = 'assets/models/labelmap.txt';

void main() {
  final present = File(_model).existsSync();

  test('real model: I/O layout matches the parser and the pipeline runs', () {
    final bytes = File(_model).readAsBytesSync();
    final model = CompiledModel.fromBuffer(
      bytes,
      accelerators: {Accelerator.cpu},
    );
    addTearDown(model.close);

    final inputSize = math.sqrt(model.inputByteSizes[0] / 4 / 3).round();
    expect(inputSize, 320);
    final outFloats = model.outputByteSizes.map((b) => b ~/ 4).toList();
    expect(detectLayout(outFloats, inputSize), OutputLayout.rawAnchors);

    final labels = File(_labels).readAsLinesSync();
    final engine = WorkerEngine(
      report: const EngineReport(
        requested: AcceleratorKind.cpu,
        effective: {AcceleratorKind.cpu},
      ),
      inputSize: inputSize,
      infer: (t) => model.run([t]),
      close: () {},
    );
    final r = processFrame(
      engine,
      syntheticShelfFrame(480, 640),
      minScore: 0.3,
      labels: labels,
    );
    // ignore: avoid_print
    print(
      'host CPU: ${r.timings.inferenceUs / 1000} ms inference, '
      '${r.detections.length} detections: '
      '${r.detections.map((d) => '${d.label} ${d.score.toStringAsFixed(2)}').join(', ')}',
    );
    // The synthetic shelf is flat coloured blocks: the real model scores
    // them below 0.07, so nothing should pass 0.3. (Before probabilities
    // were detected, a double sigmoid turned every 0 into 0.5.)
    expect(r.detections, isEmpty);
  }, skip: present ? false : 'model not fetched');
}
