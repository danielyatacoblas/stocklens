import 'dart:async';

import '../domain/accelerator.dart';
import '../domain/detector.dart';

/// Defers loading the model until it is first needed, so reading ~13 MB of
/// model bytes never delays the first frame.
///
/// [isRealModel] must be known up front (the UI labels simulated results), so
/// the caller checks that the model asset exists, which is cheap, and passes
/// [load] to read it. [warmUp] starts loading in the background, typically
/// right after the first frame, so the first scan does not wait either.
class LazyDetectorFactory implements DetectorFactory {
  LazyDetectorFactory({required this.isRealModel, required this.load});

  @override
  final bool isRealModel;

  /// Reads the model and builds the real factory. Called at most once while
  /// it succeeds; a failed load is retried on the next request.
  final Future<DetectorFactory> Function() load;

  Future<DetectorFactory>? _loading;

  /// True once the model has been loaded.
  bool get isLoaded => _loaded != null;
  DetectorFactory? _loaded;

  Future<DetectorFactory> _factory() {
    final loaded = _loaded;
    if (loaded != null) return Future.value(loaded);
    return _loading ??= load().then(
      (f) => _loaded = f,
      onError: (Object e, StackTrace s) {
        _loading = null;
        Error.throwWithStackTrace(e, s);
      },
    );
  }

  /// Starts loading without waiting. Errors surface on the next [create].
  void warmUp() => unawaited(_factory().then((_) {}, onError: (_) {}));

  @override
  Future<Detector> create(AcceleratorKind accelerator) async =>
      (await _factory()).create(accelerator);
}
