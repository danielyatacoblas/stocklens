import 'package:flutter/widgets.dart';

import '../core/design/labels.dart';
import '../domain/accelerator.dart';
import '../domain/detector.dart';
import '../domain/device.dart';

/// Milliseconds with one decimal.
String fmtMs(double v) => v.toStringAsFixed(1);

/// Signed value with one decimal, e.g. "+2.4".
String fmtSigned(double v) => '${v >= 0 ? '+' : ''}${v.toStringAsFixed(1)}';

/// Accelerator doing the work, as reported by the engine.
String engineLabel(EngineReport e, {bool isIOS = false}) {
  final base = e.active.label(isIOS: isIOS);
  if (e.narrowedToCpu) {
    return '$base (fallback from ${e.requested.label(isIOS: isIOS)})';
  }
  if (!e.fullyAccelerated && e.active != AcceleratorKind.cpu) {
    return '$base + CPU';
  }
  return base;
}

String osLabel(DeviceInfo d) {
  if (d.isAndroid) {
    return 'Android ${d.osVersion}${d.sdkInt == null ? '' : ' (API ${d.sdkInt})'}';
  }
  if (d.isIOS) return 'iOS ${d.osVersion}';
  return '${d.platform} ${d.osVersion}';
}

String phaseLabel(String phaseName) => switch (phaseName) {
  'cooldown' => 'Cooling down',
  'preparing' => 'Preparing engine',
  'warmup' => 'Warmup (discarded)',
  'measuring' => 'Measuring',
  'done' => 'Done',
  _ => phaseName,
};

/// Stable colour per label: same label, same colour, every run. Same
/// palette as the design system (chips, thumbnails, overlay).
Color colorForLabel(String label) => labelColor(label);

/// "Snapdragon 8 Gen 2 · Android 14 (API 34)", for headers.
String deviceLine(DeviceInfo d) =>
    [if (d.soc.isNotEmpty) d.soc, osLabel(d)].join(' · ');

/// Black or white, whichever reads better on [background].
Color onColor(Color background) => background.computeLuminance() > 0.45
    ? const Color(0xFF000000)
    : const Color(0xFFFFFFFF);
