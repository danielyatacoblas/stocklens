import 'package:flutter_test/flutter_test.dart';
import 'package:stocklens_bench/application/accelerator_chain.dart';
import 'package:stocklens_bench/domain/accelerator.dart';
import 'package:stocklens_bench/domain/device.dart';
import 'package:stocklens_bench/infrastructure/fake/demo_detector.dart';

import '../support/fakes_core.dart';

const all = {
  AcceleratorKind.cpu: AcceleratorAvailability.available(AcceleratorKind.cpu),
  AcceleratorKind.gpu: AcceleratorAvailability.available(AcceleratorKind.gpu),
  AcceleratorKind.npu: AcceleratorAvailability.available(AcceleratorKind.npu),
};

void main() {
  group('probeAccelerators', () {
    test('non-Qualcomm Android: NPU disabled with the SoC in the reason', () {
      final a = probeAccelerators(pixelLike);
      expect(a[AcceleratorKind.cpu]!.isAvailable, isTrue);
      expect(a[AcceleratorKind.gpu]!.isAvailable, isTrue);
      expect(a[AcceleratorKind.npu]!.isAvailable, isFalse);
      expect(a[AcceleratorKind.npu]!.reason, contains('Qualcomm HTP only'));
      expect(a[AcceleratorKind.npu]!.reason, contains('Tensor G3'));
    });

    test('Snapdragon without bundled runtime: NPU disabled, says why', () {
      final a = probeAccelerators(snapdragonLike);
      expect(a[AcceleratorKind.npu]!.reason, contains('runtime not bundled'));
    });

    test('Snapdragon with runtime bundled: NPU offered', () {
      expect(
        probeAccelerators(
          snapdragonLike,
          npuRuntimeBundled: true,
        )[AcceleratorKind.npu]!.isAvailable,
        isTrue,
      );
    });

    test('API 30 device: NPU needs API 31', () {
      const old = DeviceInfo(
        platform: 'android',
        model: 'X',
        osVersion: '11',
        soc: 'QTI SM8250',
        sdkInt: 30,
        abis: ['arm64-v8a'],
      );
      expect(
        probeAccelerators(
          old,
          npuRuntimeBundled: true,
        )[AcceleratorKind.npu]!.reason,
        contains('API 31'),
      );
    });

    test('32-bit only device: no GPU accelerator', () {
      const v7 = DeviceInfo(
        platform: 'android',
        model: 'X',
        osVersion: '12',
        sdkInt: 31,
        abis: ['armeabi-v7a'],
      );
      expect(probeAccelerators(v7)[AcceleratorKind.gpu]!.isAvailable, isFalse);
    });

    test('iOS: Core ML NPU path needs iOS 16', () {
      const ios15 = DeviceInfo(
        platform: 'ios',
        model: 'iPhone12,1',
        osVersion: '15.8',
      );
      const ios17 = DeviceInfo(
        platform: 'ios',
        model: 'iPhone15,2',
        osVersion: '17.5',
      );
      expect(
        probeAccelerators(ios15)[AcceleratorKind.npu]!.isAvailable,
        isFalse,
      );
      expect(
        probeAccelerators(ios17)[AcceleratorKind.npu]!.isAvailable,
        isTrue,
      );
      expect(
        probeAccelerators(ios17)[AcceleratorKind.gpu]!.isAvailable,
        isTrue,
      );
    });
  });

  test('fallbackOrder', () {
    expect(fallbackOrder(AcceleratorChoice.auto), [
      AcceleratorKind.npu,
      AcceleratorKind.gpu,
      AcceleratorKind.cpu,
    ]);
    expect(fallbackOrder(AcceleratorChoice.gpu), [
      AcceleratorKind.gpu,
      AcceleratorKind.cpu,
    ]);
    expect(fallbackOrder(AcceleratorChoice.cpu), [AcceleratorKind.cpu]);
  });

  group('openWithFallback', () {
    test('auto picks NPU when everything works', () async {
      final f = DemoDetectorFactory(ticker: FakeTicker());
      final o = await openWithFallback(f, AcceleratorChoice.auto, all);
      expect(o.detector.report.active, AcceleratorKind.npu);
      expect(o.didFallback, isFalse);
    });

    test('NPU fails to build -> GPU, with the error recorded', () async {
      final f = DemoDetectorFactory(
        ticker: FakeTicker(),
        failing: {AcceleratorKind.npu},
      );
      final o = await openWithFallback(f, AcceleratorChoice.auto, all);
      expect(o.detector.report.active, AcceleratorKind.gpu);
      expect(o.fallbacks.single.accelerator, AcceleratorKind.npu);
      expect(o.fallbacks.single.reason, contains('unavailable (simulated)'));
    });

    test('unavailable accelerators are skipped without trying them', () async {
      final f = DemoDetectorFactory(ticker: FakeTicker());
      final o = await openWithFallback(
        f,
        AcceleratorChoice.auto,
        probeAccelerators(pixelLike),
      );
      expect(f.created, [AcceleratorKind.gpu]);
      expect(o.fallbacks.single.reason, contains('Qualcomm'));
    });

    test(
      'runtime that silently narrows GPU to CPU counts as a fallback',
      () async {
        final f = DemoDetectorFactory(
          ticker: FakeTicker(),
          narrowed: {AcceleratorKind.gpu},
        );
        final o = await openWithFallback(f, AcceleratorChoice.gpu, all);
        expect(o.detector.report.active, AcceleratorKind.cpu);
        expect(o.fallbacks.single.reason, contains('CPU'));
        expect(f.created, [AcceleratorKind.gpu, AcceleratorKind.cpu]);
      },
    );

    test(
      'everything fails -> NoAcceleratorAvailable with every reason',
      () async {
        final f = DemoDetectorFactory(
          ticker: FakeTicker(),
          failing: AcceleratorKind.values.toSet(),
        );
        await expectLater(
          openWithFallback(f, AcceleratorChoice.auto, all),
          throwsA(
            isA<NoAcceleratorAvailable>().having(
              (e) => e.fallbacks,
              'fallbacks',
              hasLength(3),
            ),
          ),
        );
      },
    );
  });
}
