import 'dart:async';
import 'dart:isolate';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_litert/native.dart';

import '../../domain/accelerator.dart';
import '../../domain/detector.dart';
import '../../domain/entities/frame.dart';
import '../../workers/detection_worker.dart';
import '../../workers/image_convert.dart';

/// Which model file to load and how to feed it.
class ModelSpec {
  const ModelSpec({
    required this.name,
    required this.asset,
    required this.labelsAsset,
    this.normalization = Normalization.signedUnit,
    this.iouThreshold = 0.5,
    this.maxDetections = 50,
  });

  /// MediaPipe EfficientDet-Lite0 float32 (Apache-2.0), 320x320 RGB input
  /// normalized to [-1, 1]; raw outputs [1, 19206, 4] box deltas and
  /// [1, 19206, 90] class probabilities, decoded on the anchor grid in Dart.
  /// Fetched by tool/fetch_models.dart, never committed.
  static const efficientDetLite0 = ModelSpec(
    name: 'EfficientDet-Lite0 float32 (MediaPipe)',
    asset: 'assets/models/efficientdet_lite0.tflite',
    labelsAsset: 'assets/models/labelmap.txt',
  );

  final String name;
  final String asset;
  final String labelsAsset;
  final Normalization normalization;
  final double iouThreshold;
  final int maxDetections;
}

/// Builds [LiteRtDetector]s from model bytes loaded once.
class LiteRtDetectorFactory implements DetectorFactory {
  LiteRtDetectorFactory({
    required this.spec,
    required this.modelBytes,
    required this.labels,
    this.verifyParity = true,
  });

  final ModelSpec spec;
  final Uint8List modelBytes;
  final List<String> labels;

  /// Compare GPU/NPU output against a plain CPU interpreter after building.
  final bool verifyParity;

  @override
  bool get isRealModel => true;

  /// Returns null when the model is not installed (run tool/fetch_models).
  static Future<LiteRtDetectorFactory?> tryLoad(
    AssetBundle bundle, {
    ModelSpec spec = ModelSpec.efficientDetLite0,
  }) async {
    final ByteData data;
    try {
      data = await bundle.load(spec.asset);
    } catch (_) {
      return null;
    }
    final labels = await _loadLabels(bundle, spec);
    return LiteRtDetectorFactory(
      spec: spec,
      modelBytes: data.buffer.asUint8List(
        data.offsetInBytes,
        data.lengthInBytes,
      ),
      labels: labels,
    );
  }

  /// Whether the model asset is bundled, without reading it: only the asset
  /// manifest is loaded (a few KB), so this is cheap at startup.
  static Future<bool> isInstalled(
    AssetBundle bundle, {
    ModelSpec spec = ModelSpec.efficientDetLite0,
  }) async {
    try {
      final manifest = await AssetManifest.loadFromAssetBundle(bundle);
      return manifest.listAssets().contains(spec.asset);
    } catch (_) {
      return false;
    }
  }

  static Future<List<String>> _loadLabels(
    AssetBundle bundle,
    ModelSpec spec,
  ) async {
    try {
      final text = await bundle.loadString(spec.labelsAsset);
      final lines = text.split(RegExp(r'\r?\n')).map((s) => s.trim()).toList();
      while (lines.isNotEmpty && lines.last.isEmpty) {
        lines.removeLast();
      }
      return lines;
    } catch (_) {
      // Without a label map detections show up as "class N".
      return const [];
    }
  }

  @override
  Future<Detector> create(AcceleratorKind accelerator) =>
      LiteRtDetector.spawn(this, accelerator);
}

/// LiteRT CompiledModel running in its own isolate.
///
/// Conversion, inference and postprocessing all happen in the worker isolate.
/// The UI isolate only receives boxes and timings, never pixels.
class LiteRtDetector implements Detector {
  LiteRtDetector._(this._client, this.report, this.labels);

  final WorkerClient _client;

  @override
  final EngineReport report;

  @override
  final List<String> labels;

  static Future<LiteRtDetector> spawn(
    LiteRtDetectorFactory factory,
    AcceleratorKind accelerator,
  ) async {
    final client = await WorkerClient.spawn(
      _liteRtWorkerMain,
      WorkerInit(
        modelBytes: TransferableTypedData.fromList([factory.modelBytes]),
        labels: factory.labels,
        accelerator: accelerator,
        normalization: factory.spec.normalization,
        iouThreshold: factory.spec.iouThreshold,
        maxDetections: factory.spec.maxDetections,
        verifyParity: factory.verifyParity,
      ),
    );
    return LiteRtDetector._(client, client.report, factory.labels);
  }

  @override
  Future<DetectionResult> detect(FrameData frame, {double minScore = 0.4}) =>
      _client.detect(frame, minScore);

  @override
  Future<void> dispose() => _client.close();
}

/// Worker isolate entry point. Builds the CompiledModel for the requested
/// accelerator and serves detect requests.
@pragma('vm:entry-point')
void _liteRtWorkerMain(WorkerInitMessage message) {
  runWorker(message, (init) {
    final bytes = init.modelBytes.materialize().asUint8List();
    final requested = switch (init.accelerator) {
      // Mixed sets let LiteRT place unsupported ops on CPU; strict sets
      // fail the whole graph for a single unsupported op.
      AcceleratorKind.cpu => {Accelerator.cpu},
      AcceleratorKind.gpu => {Accelerator.gpu, Accelerator.cpu},
      AcceleratorKind.npu => {Accelerator.npu, Accelerator.cpu},
    };
    final model = CompiledModel.fromBuffer(
      bytes,
      accelerators: requested,
      precision: Precision.fp32,
    );

    double? deviation;
    bool? agrees;
    String? note;
    if (init.accelerator != AcceleratorKind.cpu && init.verifyParity) {
      try {
        final check = verifyCompiledModel(bytes, model);
        if (check.skipped) {
          note = 'parity not checked: ${check.skippedReason}';
        } else {
          deviation = check.relativeDeviation;
          agrees = check.agrees;
        }
      } catch (e) {
        note = 'parity check failed: $e';
      }
    }

    final effective = model.accelerators
        .map((a) => AcceleratorKind.values.byName(a.name))
        .toSet();
    final report = EngineReport(
      requested: init.accelerator,
      effective: effective,
      fullyAccelerated: model.isFullyAccelerated,
      parityDeviation: deviation,
      parityAgrees: agrees,
      note: note,
    );

    final inputSize = math.sqrt(model.inputByteSizes[0] / 4 / 3).round();
    return WorkerEngine(
      report: report,
      inputSize: inputSize,
      infer: (tensor) => model.run([tensor]),
      close: model.close,
    );
  });
}
