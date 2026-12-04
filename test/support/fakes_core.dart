import 'dart:io';

import 'package:stocklens_bench/domain/device.dart';
import 'package:stocklens_bench/domain/entities/shelf_scan.dart';
import 'package:stocklens_bench/infrastructure/export/shelf_report_export.dart';

/// Records each report instead of touching the disk (widget tests run in a
/// fake-async zone where real file IO never completes).
class FakeShelfReportWriter implements ShelfReportWriter {
  FakeShelfReportWriter({this.folder = '/fake/reports'});

  final String folder;

  /// CSV text of every report "saved", oldest first.
  final List<String> saved = [];

  @override
  Directory? get directory => Directory(folder);

  @override
  Future<File> write(
    ShelfScan scan, {
    String Function(String label)? productName,
  }) async {
    saved.add(
      productName == null
          ? shelfScanCsv(scan)
          : shelfScanCsv(scan, productName: productName),
    );
    return File('$folder/${shelfReportFileName(scan)}');
  }
}

/// Manual clock: [wait] advances time instantly.
class FakeTicker implements Ticker {
  Duration _elapsed = Duration.zero;

  @override
  Duration get elapsed => _elapsed;

  void advance(Duration d) => _elapsed += d;

  @override
  Future<void> wait(Duration d) async => _elapsed += d;
}

/// Returns queued samples in order, then repeats the last one.
class FakeThermal implements ThermalSource {
  FakeThermal([List<ThermalSample>? samples])
    : _samples =
          samples ??
          [
            const ThermalSample(
              level: ThermalLevel.none,
              batteryTempC: 30,
              headroom: 0.3,
            ),
          ];

  final List<ThermalSample> _samples;
  int reads = 0;

  @override
  Future<ThermalSample> read() async {
    final s = _samples[reads < _samples.length ? reads : _samples.length - 1];
    reads++;
    return s;
  }
}

class FakeDeviceInfo implements DeviceInfoSource {
  const FakeDeviceInfo(this.info);

  final DeviceInfo info;

  @override
  Future<DeviceInfo> load() async => info;
}

const pixelLike = DeviceInfo(
  platform: 'android',
  manufacturer: 'Google',
  model: 'Pixel 8',
  osVersion: '15',
  soc: 'Google Tensor G3',
  sdkInt: 35,
  abis: ['arm64-v8a'],
);

const snapdragonLike = DeviceInfo(
  platform: 'android',
  manufacturer: 'samsung',
  model: 'SM-S911B',
  osVersion: '14',
  soc: 'QTI SM8550',
  sdkInt: 34,
  abis: ['arm64-v8a', 'armeabi-v7a'],
);

class FailingCamera implements Exception {
  @override
  String toString() => 'No camera in tests';
}
