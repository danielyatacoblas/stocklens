/// Hardware that can run the detection model.
enum AcceleratorKind {
  cpu,
  gpu,
  npu;

  /// Platform-aware label. On iOS the GPU path is Metal and the NPU path is
  /// Core ML (Apple Neural Engine); on Android NPU means Qualcomm HTP.
  String label({bool isIOS = false}) => switch (this) {
    AcceleratorKind.cpu => 'CPU',
    AcceleratorKind.gpu => isIOS ? 'GPU (Metal)' : 'GPU',
    AcceleratorKind.npu => isIOS ? 'NPU (Core ML)' : 'NPU (HTP)',
  };
}

/// What the user asks for. [auto] walks the fallback chain NPU -> GPU -> CPU.
enum AcceleratorChoice {
  auto,
  cpu,
  gpu,
  npu;

  String get label => switch (this) {
    AcceleratorChoice.auto => 'Auto',
    AcceleratorChoice.cpu => 'CPU',
    AcceleratorChoice.gpu => 'GPU',
    AcceleratorChoice.npu => 'NPU',
  };
}

/// Whether an accelerator can be offered on this device, and why not.
class AcceleratorAvailability {
  const AcceleratorAvailability.available(this.kind)
    : isAvailable = true,
      reason = null;

  const AcceleratorAvailability.unavailable(this.kind, String this.reason)
    : isAvailable = false;

  final AcceleratorKind kind;
  final bool isAvailable;

  /// Human-readable reason shown next to a disabled option.
  final String? reason;

  @override
  String toString() =>
      'AcceleratorAvailability(${kind.name}, '
      '${isAvailable ? 'available' : 'unavailable: $reason'})';
}
