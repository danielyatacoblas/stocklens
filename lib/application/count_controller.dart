import 'dart:async';

import 'package:flutter/foundation.dart';

import '../app/app_state.dart';
import '../domain/accelerator.dart';
import '../domain/detector.dart';
import '../domain/device.dart';
import '../domain/entities/detection.dart';
import 'accelerator_chain.dart';
import 'frame_pipeline.dart';
import 'metrics_aggregator.dart';

enum SessionStatus { idle, starting, running, error }

/// Live counting session: camera -> backpressure -> detector -> counts.
class CountController extends ChangeNotifier {
  CountController(this.app, {this.thermalEvery = const Duration(seconds: 2)});

  final AppState app;
  final Duration thermalEvery;
  final MetricsAggregator _metrics = MetricsAggregator();
  late final Ticker _ticker = app.deps.tickerFactory();

  SessionStatus _status = SessionStatus.idle;
  String? _error;
  String? _sourceNote;
  FrameSource? _source;
  OpenedDetector? _opened;
  FramePipeline? _pipeline;
  List<Detection> _detections = const [];
  Map<String, int> _counts = const {};
  Map<String, int>? _frozen;
  MetricsSnapshot _snapshot = MetricsSnapshot.empty;
  ThermalSample? _thermal;
  Timer? _thermalTimer;
  bool _disposed = false;

  SessionStatus get status => _status;
  String? get error => _error;

  /// Why the still source is used instead of the camera, if it is.
  String? get sourceNote => _sourceNote;
  FrameSource? get source => _source;
  EngineReport? get engine => _opened?.detector.report;
  List<FallbackEvent> get fallbacks => _opened?.fallbacks ?? const [];
  List<Detection> get detections => _detections;

  /// Live counts, or the frozen ones while frozen.
  Map<String, int> get counts => _frozen ?? _counts;
  bool get isFrozen => _frozen != null;
  int get total => counts.values.fold(0, (a, b) => a + b);
  MetricsSnapshot get metrics => _snapshot;
  ThermalSample? get thermal => _thermal;

  Future<void> start() async {
    if (_status == SessionStatus.starting || _status == SessionStatus.running) {
      return;
    }
    _status = SessionStatus.starting;
    _error = null;
    _notify();
    try {
      await app.load();
      await _openDetector(app.settings.accelerator);
      _source = await _openSource();
      _pipeline = FramePipeline(
        process: (f) =>
            _opened!.detector.detect(f, minScore: app.settings.minScore),
        onResult: _onResult,
        onDropped: _metrics.addDropped,
        onError: (e) {
          _error = e.toString();
          _notify();
        },
      );
      await _source!.start((f) => _pipeline?.submit(f));
      _thermalTimer = Timer.periodic(thermalEvery, (_) => _readThermal());
      unawaited(_readThermal());
      _status = SessionStatus.running;
    } catch (e) {
      _status = SessionStatus.error;
      _error = e.toString();
    }
    _notify();
  }

  Future<void> _openDetector(AcceleratorChoice choice) async {
    final opened = await openWithFallback(
      app.deps.detectorFactory,
      choice,
      app.availability,
    );
    for (final f in opened.fallbacks) {
      if (app.availability[f.accelerator]?.isAvailable ?? false) {
        app.markUnavailable(f.accelerator, f.reason);
      }
    }
    _opened = opened;
  }

  Future<FrameSource> _openSource() async {
    try {
      _sourceNote = null;
      return await app.deps.cameraSource(app.settings.resolution);
    } catch (e) {
      _sourceNote =
          'Camera unavailable (${e.toString().split('\n').first}). Using still test frames.';
      return app.deps.stillSource();
    }
  }

  void _onResult(DetectionResult r) {
    _metrics.addResult(r.timings, _ticker.elapsed);
    _detections = r.detections;
    _counts = countByLabel(r.detections, only: app.settings.countClasses);
    _snapshot = _metrics.snapshot(_ticker.elapsed);
    _notify();
  }

  Future<void> _readThermal() async {
    _thermal = await app.deps.thermal.read();
    _notify();
  }

  /// Rebuilds the engine on another accelerator without stopping the camera.
  Future<void> switchAccelerator(AcceleratorChoice choice) async {
    app.settings.accelerator = choice;
    if (_status != SessionStatus.running) return;
    final old = _pipeline;
    _pipeline = null;
    await old?.close();
    await _opened?.detector.dispose();
    _opened = null;
    _metrics.reset();
    _snapshot = MetricsSnapshot.empty;
    _status = SessionStatus.starting;
    _notify();
    try {
      await _openDetector(choice);
      _pipeline = FramePipeline(
        process: (f) =>
            _opened!.detector.detect(f, minScore: app.settings.minScore),
        onResult: _onResult,
        onDropped: _metrics.addDropped,
      );
      _status = SessionStatus.running;
    } catch (e) {
      _status = SessionStatus.error;
      _error = e.toString();
    }
    _notify();
  }

  void toggleFreeze() {
    _frozen = _frozen == null ? Map.of(_counts) : null;
    _notify();
  }

  Future<void> stop() async {
    _thermalTimer?.cancel();
    _thermalTimer = null;
    await _source?.stop();
    await _pipeline?.close();
    _pipeline = null;
    await _opened?.detector.dispose();
    _opened = null;
    await _source?.dispose();
    _source = null;
    _status = SessionStatus.idle;
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(stop());
    super.dispose();
  }
}
