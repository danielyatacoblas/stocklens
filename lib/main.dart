import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import 'app/app.dart';
import 'app/app_state.dart';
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

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Fonts are bundled in assets/fonts: the app makes no network requests.
  GoogleFonts.config.allowRuntimeFetching = false;
  LicenseRegistry.addLicense(() async* {
    final ofl = await rootBundle.loadString('assets/fonts/OFL.txt');
    yield LicenseEntryWithLineBreaks(const ['Manrope'], ofl);
  });
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);

  // Real model when installed (dart run tool/fetch_models.dart), otherwise a
  // clearly labelled demo engine so the UI can still be explored.
  final DetectorFactory factory = _forceDemo
      ? DemoDetectorFactory()
      : await LiteRtDetectorFactory.tryLoad(rootBundle) ??
            DemoDetectorFactory();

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
}
