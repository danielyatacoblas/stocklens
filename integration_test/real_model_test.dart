// Runs the bundled EfficientDet-Lite0 through the real worker isolate and
// LiteRT CompiledModel on the device, with the real fallback chain.
// Skipped when the model was not fetched (tool/fetch_models.dart).
// Run: flutter test integration_test/real_model_test.dart -d <device>
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:stocklens_bench/application/accelerator_chain.dart';
import 'package:stocklens_bench/domain/accelerator.dart';
import 'package:stocklens_bench/infrastructure/device/platform_device.dart';
import 'package:stocklens_bench/infrastructure/fake/still_frame_source.dart';
import 'package:stocklens_bench/infrastructure/litert/litert_detector.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('real model: fallback chain + isolate inference on device', (
    tester,
  ) async {
    final factory = await LiteRtDetectorFactory.tryLoad(rootBundle);
    if (factory == null) {
      markTestSkipped('model not fetched');
      return;
    }
    expect(factory.labels, hasLength(90));

    final device = await const PlatformDeviceInfoSource().load();
    final availability = probeAccelerators(device);
    final opened = await tester.runAsync(
      () => openWithFallback(factory, AcceleratorChoice.auto, availability),
    );
    final detector = opened!.detector;
    try {
      // ignore: avoid_print
      print(
        'device: ${device.displayName} (${device.soc}, API ${device.sdkInt}); '
        'engine: ${detector.report.toMap()}; fallbacks: ${opened.fallbacks}',
      );
      final frame = syntheticShelfFrame(480, 640);
      final results = <int>[];
      for (var i = 0; i < 5; i++) {
        final r = await tester.runAsync(() => detector.detect(frame));
        results.add(r!.timings.inferenceUs);
        // Flat synthetic blocks: the real model must not see products here.
        expect(r.detections, isEmpty);
      }
      // ignore: avoid_print
      print('inference us: $results');
      expect(results.every((us) => us > 0), isTrue);
    } finally {
      await tester.runAsync(detector.dispose);
    }
  });
}
