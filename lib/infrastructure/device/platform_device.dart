import 'dart:io';

import 'package:flutter/services.dart';

import '../../domain/device.dart';

const _channel = MethodChannel('stocklens/device');

/// Device facts from MainActivity.kt / AppDelegate.swift.
class PlatformDeviceInfoSource implements DeviceInfoSource {
  const PlatformDeviceInfoSource({this.channel = _channel});

  final MethodChannel channel;

  @override
  Future<DeviceInfo> load() async {
    final platform = Platform.isAndroid
        ? 'android'
        : (Platform.isIOS ? 'ios' : Platform.operatingSystem);
    Map<dynamic, dynamic>? m;
    try {
      m = await channel.invokeMapMethod<dynamic, dynamic>('getDeviceInfo');
    } catch (_) {
      m = null;
    }
    return DeviceInfo(
      platform: platform,
      manufacturer: m?['manufacturer'] as String? ?? '',
      model: m?['model'] as String? ?? 'Unknown device',
      osVersion: m?['release'] as String? ?? Platform.operatingSystemVersion,
      soc: m?['soc'] as String? ?? '',
      sdkInt: m?['sdkInt'] as int?,
      abis: (m?['abis'] as List<dynamic>?)?.cast<String>() ?? const [],
    );
  }
}

/// Thermal status, battery temperature and Android thermal headroom.
///
/// Headroom is rate-limited on the native side (one OS call per 10 s, as
/// Android requires); NaN from the OS becomes null.
class PlatformThermalSource implements ThermalSource {
  const PlatformThermalSource({this.channel = _channel});

  final MethodChannel channel;

  @override
  Future<ThermalSample> read() async {
    final status = await _call<int>('getThermalStatus');
    final temp = await _call<double>('getBatteryTemperature');
    final headroom = await _call<double>('getThermalHeadroom', {
      'forecastSeconds': 10,
    });
    return ThermalSample(
      level: thermalLevelFromCode(status),
      batteryTempC: temp,
      headroom: headroom == null || headroom.isNaN ? null : headroom,
    );
  }

  Future<T?> _call<T>(String method, [Object? args]) async {
    try {
      return await channel.invokeMethod<T>(method, args);
    } catch (_) {
      return null;
    }
  }
}

/// PowerManager.THERMAL_STATUS_* code -> [ThermalLevel]. Null or -1 = unknown.
ThermalLevel thermalLevelFromCode(int? code) =>
    code == null || code < 0 || code > 6
    ? ThermalLevel.unknown
    : ThermalLevel.values[code];
