import 'dart:io';

import 'package:stocklens_bench/app/app_state.dart';
import 'package:stocklens_bench/domain/device.dart';
import 'package:stocklens_bench/infrastructure/export/result_exporter.dart';
import 'package:stocklens_bench/infrastructure/export/shelf_report_export.dart';
import 'package:stocklens_bench/infrastructure/fake/demo_detector.dart';
import 'package:stocklens_bench/infrastructure/fake/still_frame_source.dart';

import 'fakes_core.dart';

export 'fakes_core.dart';
export 'sample_session.dart';

/// Fixed "now" for widget tests and goldens (a Thursday late morning).
final testNow = DateTime(2026, 12, 3, 11, 30);

/// Dependencies for widget tests: demo engine on a fake clock, no camera,
/// fake thermal and device.
AppDependencies testDeps({
  DeviceInfo device = pixelLike,
  FakeTicker? ticker,
  FakeThermal? thermal,
  DemoDetectorFactory? factory,
  Directory? exportDir,
  ShelfReportWriter? reportWriter,
  DateTime Function()? clock,
  OnboardingStore onboarding = const MemoryOnboardingStore(done: true),
  PreferencesStore preferences = const MemoryPreferencesStore(),
}) {
  final t = ticker ?? FakeTicker();
  return AppDependencies(
    detectorFactory: factory ?? DemoDetectorFactory(ticker: t, jitter: false),
    cameraSource: (_) async => throw FailingCamera(),
    stillSource: StillFrameSource.new,
    thermal: thermal ?? FakeThermal(),
    deviceInfo: FakeDeviceInfo(device),
    writer: BenchmarkFileWriter(
      directory: exportDir ?? Directory.systemTemp.createTempSync('stocklens'),
    ),
    reportWriter: reportWriter ?? FakeShelfReportWriter(),
    tickerFactory: () => t,
    clock: clock ?? () => testNow,
    onboarding: onboarding,
    preferences: preferences,
  );
}
