import 'package:flutter/widgets.dart';

import '../application/accelerator_chain.dart';
import 'version.dart' as app_version;
import '../domain/accelerator.dart';
import '../domain/detector.dart';
import '../domain/device.dart';
import '../domain/entities/benchmark_run.dart';
import '../infrastructure/export/result_exporter.dart';
import '../infrastructure/fake/still_frame_source.dart';
import '../infrastructure/fake/demo_store.dart';
import '../application/scan_repository.dart';

/// Everything that touches the platform, injected so tests can swap it.
class AppDependencies {
  const AppDependencies({
    required this.detectorFactory,
    required this.cameraSource,
    required this.stillSource,
    required this.thermal,
    required this.deviceInfo,
    required this.writer,
    required this.tickerFactory,
    this.onboarding = const MemoryOnboardingStore(done: true),
    this.clock = DateTime.now,
    this.appVersion = app_version.appVersion,
    this.modelName = 'EfficientDet-Lite0 float32',
    this.npuRuntimeBundled = false,
  });

  final DetectorFactory detectorFactory;

  /// Opens the camera. May throw (no camera, permission denied).
  final FrameSourceFactory cameraSource;
  final StillFrameSource Function() stillSource;
  final ThermalSource thermal;
  final DeviceInfoSource deviceInfo;
  final BenchmarkFileWriter writer;
  final Ticker Function() tickerFactory;

  /// Remembers whether the onboarding was seen.
  final OnboardingStore onboarding;

  /// Wall clock for dates in the UI and the sample data (fixed in tests).
  final DateTime Function() clock;
  final String appVersion;
  final String modelName;

  /// Set when the Qualcomm HTP runtime is packaged (Gradle property
  /// flutterLitert.qualcommNpuRuntimeDir, passed with --dart-define).
  final bool npuRuntimeBundled;
}

/// User settings. In memory: the app has no account and stores nothing.
class Settings extends ChangeNotifier {
  AcceleratorChoice _accelerator = AcceleratorChoice.auto;
  String _resolution = 'medium';
  double _minScore = 0.4;
  Set<String> _countClasses = {};
  Duration _benchmarkDuration = const Duration(seconds: 60);

  AcceleratorChoice get accelerator => _accelerator;
  String get resolution => _resolution;
  double get minScore => _minScore;

  /// Labels to count. Empty = all.
  Set<String> get countClasses => _countClasses;
  Duration get benchmarkDuration => _benchmarkDuration;

  set accelerator(AcceleratorChoice v) => _set(() => _accelerator = v);
  set resolution(String v) => _set(() => _resolution = v);
  set minScore(double v) => _set(() => _minScore = v.clamp(0.05, 0.95));
  set countClasses(Set<String> v) => _set(() => _countClasses = {...v});
  set benchmarkDuration(Duration v) => _set(() => _benchmarkDuration = v);

  void toggleClass(String label) {
    final next = {..._countClasses};
    next.contains(label) ? next.remove(label) : next.add(label);
    countClasses = next;
  }

  void _set(void Function() change) {
    change();
    notifyListeners();
  }
}

/// App-wide state: device, accelerator availability, settings, last results.
class AppState extends ChangeNotifier {
  AppState(this.deps, {ScanRepository? scans})
    : scans = scans ?? demoRepository(deps.clock());

  final AppDependencies deps;
  final Settings settings = Settings();

  /// Shelves and scans. Starts with sample data (labelled as such).
  final ScanRepository scans;

  bool? _onboardingDone;

  /// Null until [loadOnboarding] finished.
  bool? get onboardingDone => _onboardingDone;

  Future<void> loadOnboarding() async {
    _onboardingDone = await deps.onboarding.isDone();
    notifyListeners();
  }

  Future<void> completeOnboarding() async {
    _onboardingDone = true;
    notifyListeners();
    await deps.onboarding.markDone();
  }

  DeviceInfo? _device;
  Map<AcceleratorKind, AcceleratorAvailability> _availability = const {};
  BenchmarkSession? _lastSession;
  bool _loading = false;

  DeviceInfo? get device => _device;
  Map<AcceleratorKind, AcceleratorAvailability> get availability =>
      _availability;
  BenchmarkSession? get lastSession => _lastSession;
  bool get isLoading => _loading;
  bool get isDemo => !deps.detectorFactory.isRealModel;
  bool get isIOS => _device?.isIOS ?? false;

  Future<void> load() async {
    if (_loading || _device != null) return;
    _loading = true;
    notifyListeners();
    final d = await deps.deviceInfo.load();
    _device = d;
    _availability = probeAccelerators(
      d,
      npuRuntimeBundled: deps.npuRuntimeBundled,
    );
    _loading = false;
    notifyListeners();
  }

  /// Marks an accelerator unusable after a real attempt failed.
  void markUnavailable(AcceleratorKind kind, String reason) {
    _availability = {
      ..._availability,
      kind: AcceleratorAvailability.unavailable(kind, reason),
    };
    notifyListeners();
  }

  set lastSession(BenchmarkSession? s) {
    _lastSession = s;
    notifyListeners();
  }
}

/// Exposes [AppState] to the widget tree.
class AppScope extends InheritedNotifier<AppState> {
  const AppScope({super.key, required AppState state, required super.child})
    : super(notifier: state);

  static AppState of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppScope>();
    assert(scope != null, 'AppScope missing');
    return scope!.notifier!;
  }

  /// Read without subscribing to changes.
  static AppState read(BuildContext context) =>
      context.getInheritedWidgetOfExactType<AppScope>()!.notifier!;
}

/// Persists the "onboarding seen" flag.
abstract interface class OnboardingStore {
  Future<bool> isDone();
  Future<void> markDone();
}

class MemoryOnboardingStore implements OnboardingStore {
  const MemoryOnboardingStore({this.done = false});

  final bool done;

  @override
  Future<bool> isDone() async => done;

  @override
  Future<void> markDone() async {}
}
