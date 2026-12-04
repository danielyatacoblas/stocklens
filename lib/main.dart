import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import 'app/app.dart';
import 'app/app_state.dart';
import 'application/lazy_detector_factory.dart';
import 'domain/detector.dart';
import 'domain/device.dart';
import 'infrastructure/camera/camera_frame_source.dart';
import 'infrastructure/device/file_onboarding_store.dart';
import 'infrastructure/device/file_preferences_store.dart';
import 'infrastructure/device/platform_device.dart';
import 'infrastructure/export/result_exporter.dart';
import 'infrastructure/fake/demo_detector.dart';
import 'infrastructure/fake/still_frame_source.dart';
import 'infrastructure/litert/litert_detector.dart';

/// Set with --dart-define=NPU_RUNTIME_BUNDLED=true when the Qualcomm HTP
/// runtime is packaged (see README, "NPU on Android").
const _npuRuntimeBundled = bool.fromEnvironment('NPU_RUNTIME_BUNDLED');

/// --dart-define=DEMO=true forces the simulated engine and the sample shelf
/// image instead of the camera (store demos, screenshots, emulators).
const _forceDemo = bool.fromEnvironment('DEMO');

/// --dart-define=EAGER_MODEL=true reads the model before the first frame, as
/// v0.2 did. Kept to measure startup A/B (see docs/performance.md).
const _eagerModel = bool.fromEnvironment('EAGER_MODEL');

Future<void> main() async {
  final startup = Stopwatch()..start();
  WidgetsFlutterBinding.ensureInitialized();
  // Fonts are bundled in assets/fonts: the app makes no network requests.
  GoogleFonts.config.allowRuntimeFetching = false;
  LicenseRegistry.addLicense(() async* {
    final ofl = await rootBundle.loadString('assets/fonts/OFL.txt');
    yield LicenseEntryWithLineBreaks(const ['Manrope'], ofl);
  });
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);

  // Real model when installed (dart run tool/fetch_models.dart), otherwise a
  // clearly labelled demo engine so the UI can still be explored. The model
  // is read after the first frame, not before it.
  LazyDetectorFactory? lazy;
  final DetectorFactory factory;
  if (_forceDemo) {
    factory = DemoDetectorFactory();
  } else if (_eagerModel) {
    factory = await _timedLoad() ?? DemoDetectorFactory();
  } else if (await LiteRtDetectorFactory.isInstalled(rootBundle)) {
    factory = lazy = LazyDetectorFactory(
      isRealModel: true,
      load: () async =>
          await _timedLoad() ??
          (throw StateError('Model asset could not be read')),
    );
  } else {
    factory = DemoDetectorFactory();
  }

  final deps = AppDependencies(
    detectorFactory: factory,
    cameraSource: _forceDemo
        ? (_) async => throw StateError('Demo mode: using the sample shelf')
        : CameraFrameSource.open,
    stillSource: StillFrameSource.new,
    thermal: const PlatformThermalSource(),
    deviceInfo: const PlatformDeviceInfoSource(),
    writer: const BenchmarkFileWriter(),
    tickerFactory: RealTicker.new,
    onboarding: const FileOnboardingStore(),
    preferences: const FilePreferencesStore(),
    npuRuntimeBundled: _npuRuntimeBundled,
  );
  final state = AppState(deps);
  await state.loadPreferences();
  runApp(StockLensApp(state: state, brandFonts: true));

  await WidgetsBinding.instance.waitUntilFirstFrameRasterized;
  final mode = _forceDemo ? 'demo' : (_eagerModel ? 'eager' : 'lazy');
  // One line in logcat / the console; tool/measure_startup.sh reads it.
  debugPrint(
    'StockLens startup: first frame ${startup.elapsedMilliseconds} ms '
    '(model $mode)',
  );
  lazy?.warmUp();
}

/// Reads the model and logs how long it took (tool/measure_startup.sh).
Future<LiteRtDetectorFactory?> _timedLoad() async {
  final t = Stopwatch()..start();
  final factory = await LiteRtDetectorFactory.tryLoad(rootBundle);
  debugPrint('StockLens startup: model read ${t.elapsedMilliseconds} ms');
  return factory;
}
