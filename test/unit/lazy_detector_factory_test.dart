import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:stocklens_bench/application/lazy_detector_factory.dart';
import 'package:stocklens_bench/domain/accelerator.dart';
import 'package:stocklens_bench/domain/detector.dart';
import 'package:stocklens_bench/infrastructure/fake/demo_detector.dart';

void main() {
  test('does not load the model until a detector is needed', () async {
    var loads = 0;
    final inner = DemoDetectorFactory();
    final lazy = LazyDetectorFactory(
      isRealModel: true,
      load: () async {
        loads++;
        return inner;
      },
    );

    expect(lazy.isRealModel, isTrue);
    expect(lazy.isLoaded, isFalse);
    expect(loads, 0);

    final d = await lazy.create(AcceleratorKind.cpu);
    expect(loads, 1);
    expect(lazy.isLoaded, isTrue);
    expect(inner.created, [AcceleratorKind.cpu]);
    await d.dispose();
  });

  test('concurrent requests share one load', () async {
    var loads = 0;
    final gate = Completer<DetectorFactory>();
    final lazy = LazyDetectorFactory(
      isRealModel: true,
      load: () {
        loads++;
        return gate.future;
      },
    );

    lazy.warmUp();
    final a = lazy.create(AcceleratorKind.cpu);
    final b = lazy.create(AcceleratorKind.gpu);
    gate.complete(DemoDetectorFactory());
    final detectors = await Future.wait([a, b]);

    expect(loads, 1);
    expect(detectors.map((d) => d.report.requested), [
      AcceleratorKind.cpu,
      AcceleratorKind.gpu,
    ]);
  });

  test('warmUp loads in the background and swallows errors', () async {
    var loads = 0;
    final lazy = LazyDetectorFactory(
      isRealModel: true,
      load: () async {
        loads++;
        throw StateError('asset missing');
      },
    );

    lazy.warmUp();
    await pumpEventQueue();
    expect(loads, 1);
    expect(lazy.isLoaded, isFalse);
  });

  test('a failed load is retried on the next request', () async {
    var loads = 0;
    final lazy = LazyDetectorFactory(
      isRealModel: true,
      load: () async {
        loads++;
        if (loads == 1) throw StateError('busy');
        return DemoDetectorFactory();
      },
    );

    await expectLater(lazy.create(AcceleratorKind.cpu), throwsStateError);
    final d = await lazy.create(AcceleratorKind.cpu);
    expect(loads, 2);
    expect(d.report.requested, AcceleratorKind.cpu);
  });
}
