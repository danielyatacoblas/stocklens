import '../domain/accelerator.dart';
import '../domain/detector.dart';
import '../domain/device.dart';

/// Static capability check: which accelerators are worth trying here.
/// The final word comes from actually building the engine (see
/// [openWithFallback]); this only removes options that cannot work.
Map<AcceleratorKind, AcceleratorAvailability> probeAccelerators(
  DeviceInfo device, {
  bool npuRuntimeBundled = false,
}) {
  final result = <AcceleratorKind, AcceleratorAvailability>{
    AcceleratorKind.cpu: const AcceleratorAvailability.available(
      AcceleratorKind.cpu,
    ),
  };

  if (device.isAndroid) {
    final arm64OrX86 =
        device.abis.isEmpty ||
        device.abis.any((a) => a == 'arm64-v8a' || a == 'x86_64');
    result[AcceleratorKind.gpu] = arm64OrX86
        ? const AcceleratorAvailability.available(AcceleratorKind.gpu)
        : const AcceleratorAvailability.unavailable(
            AcceleratorKind.gpu,
            'GPU accelerator ships for arm64-v8a and x86_64 only',
          );

    final sdk = device.sdkInt ?? 0;
    final soc = '${device.soc} ${device.manufacturer}'.toLowerCase();
    final qualcomm =
        soc.contains('qualcomm') ||
        soc.contains('qcom') ||
        soc.contains('snapdragon') ||
        RegExp(r'\bsm\d{4}').hasMatch(soc);
    String? npuReason;
    if (sdk < 31) {
      npuReason = 'NPU needs Android 12+ (API 31); this device is API $sdk';
    } else if (!device.abis.contains('arm64-v8a')) {
      npuReason = 'NPU needs arm64-v8a';
    } else if (!qualcomm) {
      npuReason =
          'NPU path supports Qualcomm HTP only; this SoC is '
          '${device.soc.isEmpty ? 'unknown' : device.soc}';
    } else if (!npuRuntimeBundled) {
      npuReason =
          'Qualcomm HTP runtime not bundled in this build '
          '(see README, "NPU on Android")';
    }
    result[AcceleratorKind.npu] = npuReason == null
        ? const AcceleratorAvailability.available(AcceleratorKind.npu)
        : AcceleratorAvailability.unavailable(AcceleratorKind.npu, npuReason);
  } else if (device.isIOS) {
    result[AcceleratorKind.gpu] = const AcceleratorAvailability.available(
      AcceleratorKind.gpu,
    );
    final major = int.tryParse(device.osVersion.split('.').first) ?? 0;
    result[AcceleratorKind.npu] = major >= 16
        ? const AcceleratorAvailability.available(AcceleratorKind.npu)
        : AcceleratorAvailability.unavailable(
            AcceleratorKind.npu,
            'Core ML Neural Engine path needs iOS 16+; this is iOS ${device.osVersion}',
          );
  } else {
    for (final k in [AcceleratorKind.gpu, AcceleratorKind.npu]) {
      result[k] = AcceleratorAvailability.unavailable(
        k,
        'Not supported on ${device.platform}',
      );
    }
  }
  return result;
}

/// Order in which accelerators are tried for a user choice.
List<AcceleratorKind> fallbackOrder(AcceleratorChoice choice) =>
    switch (choice) {
      AcceleratorChoice.auto || AcceleratorChoice.npu => const [
        AcceleratorKind.npu,
        AcceleratorKind.gpu,
        AcceleratorKind.cpu,
      ],
      AcceleratorChoice.gpu => const [AcceleratorKind.gpu, AcceleratorKind.cpu],
      AcceleratorChoice.cpu => const [AcceleratorKind.cpu],
    };

/// One skipped step in the chain, shown to the user.
class FallbackEvent {
  const FallbackEvent(this.accelerator, this.reason);

  final AcceleratorKind accelerator;
  final String reason;

  @override
  String toString() => '${accelerator.name}: $reason';
}

class OpenedDetector {
  const OpenedDetector(this.detector, this.fallbacks);

  final Detector detector;

  /// Every accelerator skipped before [detector], with the reason.
  final List<FallbackEvent> fallbacks;

  bool get didFallback => fallbacks.isNotEmpty;
}

class NoAcceleratorAvailable implements Exception {
  const NoAcceleratorAvailable(this.fallbacks);

  final List<FallbackEvent> fallbacks;

  @override
  String toString() => 'No accelerator could run the model: $fallbacks';
}

/// Walks [fallbackOrder] for [choice]: skips accelerators the probe marked
/// unavailable, then tries to build each remaining one. A build that throws,
/// or one the runtime silently narrowed to CPU, counts as a fallback and the
/// next accelerator is tried. CPU is always the last resort.
Future<OpenedDetector> openWithFallback(
  DetectorFactory factory,
  AcceleratorChoice choice,
  Map<AcceleratorKind, AcceleratorAvailability> availability,
) async {
  final events = <FallbackEvent>[];
  for (final kind in fallbackOrder(choice)) {
    final a = availability[kind];
    if (a != null && !a.isAvailable) {
      events.add(FallbackEvent(kind, a.reason ?? 'unavailable'));
      continue;
    }
    Detector detector;
    try {
      detector = await factory.create(kind);
    } catch (e) {
      events.add(FallbackEvent(kind, _shortError(e)));
      continue;
    }
    if (kind != AcceleratorKind.cpu && detector.report.narrowedToCpu) {
      events.add(FallbackEvent(kind, 'runtime placed the whole model on CPU'));
      await detector.dispose();
      continue;
    }
    return OpenedDetector(detector, events);
  }
  throw NoAcceleratorAvailable(events);
}

String _shortError(Object e) {
  final s = e.toString().split('\n').first;
  return s.length > 160 ? '${s.substring(0, 157)}...' : s;
}
