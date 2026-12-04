import 'dart:async';

import 'entities/frame.dart';

import 'package:flutter/widgets.dart';

/// Device facts used to decide which accelerators to offer.
class DeviceInfo {
  const DeviceInfo({
    required this.platform,
    required this.model,
    required this.osVersion,
    this.manufacturer = '',
    this.soc = '',
    this.sdkInt,
    this.abis = const [],
  });

  /// 'android' or 'ios' (or 'test').
  final String platform;
  final String manufacturer;
  final String model;
  final String osVersion;

  /// SoC name when Android exposes it (API 31+), else Build.HARDWARE.
  final String soc;

  /// Android API level. Null on iOS.
  final int? sdkInt;
  final List<String> abis;

  bool get isAndroid => platform == 'android';
  bool get isIOS => platform == 'ios';

  String get displayName =>
      [manufacturer, model].where((s) => s.isNotEmpty).join(' ');

  Map<String, Object?> toMap() => {
    'platform': platform,
    'manufacturer': manufacturer,
    'model': model,
    'osVersion': osVersion,
    'soc': soc,
    'sdkInt': sdkInt,
    'abis': abis,
  };
}

abstract interface class DeviceInfoSource {
  Future<DeviceInfo> load();
}

/// OS thermal status, same scale on Android (PowerManager) and iOS
/// (ProcessInfo.thermalState maps to none/light/moderate/severe/critical).
enum ThermalLevel {
  none,
  light,
  moderate,
  severe,
  critical,
  emergency,
  shutdown,
  unknown;

  String get label => switch (this) {
    ThermalLevel.none => 'Normal',
    ThermalLevel.light => 'Light',
    ThermalLevel.moderate => 'Moderate',
    ThermalLevel.severe => 'Severe',
    ThermalLevel.critical => 'Critical',
    ThermalLevel.emergency => 'Emergency',
    ThermalLevel.shutdown => 'Shutdown',
    ThermalLevel.unknown => 'n/a',
  };
}

/// One thermal reading. Fields are null when the platform cannot provide them.
class ThermalSample {
  const ThermalSample({
    required this.level,
    this.headroom,
    this.batteryTempC,
    this.elapsed = Duration.zero,
  });

  final ThermalLevel level;

  /// Android 11+ getThermalHeadroom: 0.0 (cool) .. 1.0 (throttling). Null when
  /// unsupported (API < 30, NaN from the OS).
  final double? headroom;
  final double? batteryTempC;

  /// Time since the start of the recording this sample belongs to.
  final Duration elapsed;

  ThermalSample at(Duration t) => ThermalSample(
    level: level,
    headroom: headroom,
    batteryTempC: batteryTempC,
    elapsed: t,
  );

  Map<String, Object?> toMap() => {
    'tMs': elapsed.inMilliseconds,
    'level': level.name,
    'headroom': headroom,
    'batteryTempC': batteryTempC,
  };
}

abstract interface class ThermalSource {
  /// Reads the current state. Never throws: unknown values come back null.
  Future<ThermalSample> read();
}

/// A stream of frames, from the camera or a fixed clip.
abstract interface class FrameSource {
  /// Human-readable name ("Back camera", "Still test frames").
  String get name;

  bool get isLive;

  Future<void> start(void Function(FrameData frame) onFrame);

  Future<void> stop();

  /// Widget shown under the detection overlay.
  Widget buildPreview(BuildContext context);

  Future<void> dispose();
}

/// Called with the resolution preset name ("low", "medium", "high").
typedef FrameSourceFactory = Future<FrameSource> Function(String resolution);

/// Cheap and safe to call: used by sources that need a clock.
typedef Clock = DateTime Function();

/// Timer abstraction so long-running logic can be tested without waiting.
abstract interface class Ticker {
  Duration get elapsed;
  Future<void> wait(Duration d);
}

class RealTicker implements Ticker {
  RealTicker() : _sw = Stopwatch()..start();
  final Stopwatch _sw;

  @override
  Duration get elapsed => _sw.elapsed;

  @override
  Future<void> wait(Duration d) => Future<void>.delayed(d);
}
