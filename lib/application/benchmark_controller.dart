import 'dart:io';

import 'package:flutter/foundation.dart';

import '../app/app_state.dart';
import '../domain/accelerator.dart';
import '../domain/device.dart';
import '../domain/entities/benchmark_run.dart';
import '../domain/entities/frame.dart';
import 'benchmark_runner.dart';

/// Point of a live chart: x = seconds since the run started.
class SeriesPoint {
  const SeriesPoint(this.t, this.v);

  final double t;
  final double v;
}

/// Drives the Benchmark screen: selection, live charts, results, export.
class BenchmarkController extends ChangeNotifier {
  BenchmarkController(
    this.app, {
    this.warmup = const Duration(seconds: 5),
    BenchmarkRunner? runner,
  }) : _runnerOverride = runner {
    _selected = _defaultSelection();
    // The tab can be built before the device probe finishes: adopt the
    // available accelerators once they are known, unless the user chose.
    app.addListener(_onAppChanged);
  }

  bool _userPicked = false;

  Set<AcceleratorKind> _defaultSelection() {
    final s = {
      for (final e in app.availability.entries)
        if (e.value.isAvailable) e.key,
    };
    return s.isEmpty ? {AcceleratorKind.cpu} : s;
  }

  void _onAppChanged() {
    if (_userPicked || _running) return;
    final next = _defaultSelection();
    if (next.length != _selected.length || !next.containsAll(_selected)) {
      _selected = next;
      _notify();
    }
  }

  final AppState app;
  final Duration warmup;
  final BenchmarkRunner? _runnerOverride;

  late Set<AcceleratorKind> _selected;
  bool _useCamera = false;
  bool _running = false;
  BenchmarkProgress? _progress;
  CancelToken? _cancel;
  String? _error;
  List<File> _exported = const [];
  int _sessions = 0;
  final Map<AcceleratorKind, List<SeriesPoint>> _latency = {};
  final Map<AcceleratorKind, List<SeriesPoint>> _temperature = {};
  bool _disposed = false;

  Set<AcceleratorKind> get selected => _selected;
  bool get useCamera => _useCamera;
  bool get isRunning => _running;
  BenchmarkProgress? get progress => _progress;
  String? get error => _error;
  List<File> get exported => _exported;
  Map<AcceleratorKind, List<SeriesPoint>> get latency => _latency;
  Map<AcceleratorKind, List<SeriesPoint>> get temperature => _temperature;
  BenchmarkSession? get session => app.lastSession;

  void toggle(AcceleratorKind k) {
    if (_running) return;
    final next = {..._selected};
    next.contains(k) ? next.remove(k) : next.add(k);
    _userPicked = true;
    _selected = next;
    _notify();
  }

  set useCamera(bool v) {
    if (_running) return;
    _useCamera = v;
    _notify();
  }

  Future<void> start() async {
    if (_running || _selected.isEmpty) return;
    _running = true;
    _error = null;
    _exported = const [];
    _latency.clear();
    _temperature.clear();
    _cancel = CancelToken();
    _notify();

    final deps = app.deps;
    await app.load();
    FrameSource? camera;
    FrameData? latest;
    var inputName = 'still synthetic shelf';
    final still = deps.stillSource();
    Future<FrameData> Function() next;
    if (_useCamera) {
      try {
        camera = await deps.cameraSource(app.settings.resolution);
        await camera.start((f) => latest = f);
        inputName = 'fixed camera (${app.settings.resolution})';
      } catch (e) {
        _error = 'Camera unavailable, using still frames: $e';
        camera = null;
      }
    }
    next = () async {
      if (camera != null) {
        while (latest == null) {
          await Future<void>.delayed(const Duration(milliseconds: 5));
        }
        return latest!;
      }
      return still.frame;
    };

    final order = AcceleratorKind.values.where(_selected.contains).toList();
    final config = BenchmarkConfig(
      accelerators: order,
      warmup: warmup,
      duration: app.settings.benchmarkDuration,
      rotateBy: _sessions++,
      minScore: app.settings.minScore,
    );
    final runner =
        _runnerOverride ??
        BenchmarkRunner(
          factory: deps.detectorFactory,
          nextFrame: next,
          thermal: deps.thermal,
          ticker: deps.tickerFactory(),
        );
    final startedAt = DateTime.now();
    try {
      final runs = await runner.run(
        config,
        cancel: _cancel,
        onProgress: (p) {
          _progress = p;
          _notify();
        },
        onSample: (k, ms, t) {
          final list = _latency.putIfAbsent(k, () => []);
          // Keep charts light: at most ~10 points per second.
          if (list.isEmpty || t.inMilliseconds / 1000 - list.last.t >= 0.1) {
            list.add(SeriesPoint(t.inMilliseconds / 1000, ms));
          }
        },
        onThermal: (k, s) {
          final c = s.batteryTempC;
          if (c != null) {
            _temperature
                .putIfAbsent(k, () => [])
                .add(SeriesPoint(s.elapsed.inMilliseconds / 1000, c));
          }
        },
      );
      app.lastSession = BenchmarkSession(
        device: app.device!,
        appVersion: deps.appVersion,
        modelName: app.isDemo ? 'DEMO (simulated engine)' : deps.modelName,
        inputName: inputName,
        warmup: warmup,
        duration: app.settings.benchmarkDuration,
        runs: runs,
        startedAt: startedAt,
      );
    } catch (e) {
      _error = e.toString();
    } finally {
      await camera?.dispose();
      await still.dispose();
      _running = false;
      _notify();
    }
  }

  void cancel() => _cancel?.cancel();

  Future<void> export() async {
    final s = app.lastSession;
    if (s == null) return;
    try {
      _exported = await app.deps.writer.write(s);
    } catch (e) {
      _error = 'Export failed: $e';
    }
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    app.removeListener(_onAppChanged);
    _cancel?.cancel();
    super.dispose();
  }
}
