import 'package:stocklens_bench/domain/device.dart';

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
