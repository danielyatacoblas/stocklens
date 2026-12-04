import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../../domain/entities/benchmark_run.dart';

const csvHeader = [
  'started_at',
  'device',
  'soc',
  'os',
  'app_version',
  'model',
  'input',
  'requested',
  'active',
  'effective',
  'fully_accelerated',
  'parity_deviation_pct',
  'parity_ok',
  'p50_ms',
  'p95_ms',
  'mean_ms',
  'inference_p50_ms',
  'inference_p95_ms',
  'fps',
  'frames',
  'measured_s',
  'peak_thermal',
  'battery_temp_start_c',
  'battery_temp_end_c',
  'battery_delta_c',
  'error',
];

/// One CSV cell with RFC 4180 quoting: wrapped in quotes when it holds a
/// comma, quote or line break, inner quotes doubled. Null is empty.
String csvCell(Object? v) {
  final t = v == null ? '' : '$v';
  return t.contains(RegExp(r'[",\n\r]')) ? '"${t.replaceAll('"', '""')}"' : t;
}

/// One CSV row per accelerator run. RFC 4180 quoting.
String benchmarkToCsv(BenchmarkSession s) {
  String f(double? v, [int digits = 2]) =>
      v == null ? '' : v.toStringAsFixed(digits);

  final rows = <List<Object?>>[csvHeader];
  for (final r in s.runs) {
    final e = r.engine;
    rows.add([
      r.startedAt.toIso8601String(),
      s.device.displayName,
      s.device.soc,
      '${s.device.platform} ${s.device.osVersion}',
      s.appVersion,
      s.modelName,
      s.inputName,
      r.requested.name,
      e?.active.name ?? '',
      e?.effective.map((a) => a.name).join('+') ?? '',
      e?.fullyAccelerated,
      e?.parityDeviation == null ? '' : f(e!.parityDeviation! * 100, 3),
      e?.parityAgrees,
      f(r.total.p50Ms),
      f(r.total.p95Ms),
      f(r.total.meanMs),
      f(r.inference.p50Ms),
      f(r.inference.p95Ms),
      f(r.fps, 1),
      r.frames,
      f(r.measuredFor.inMilliseconds / 1000, 1),
      r.peakThermal.name,
      f(r.thermalStart?.batteryTempC, 1),
      f(r.thermalEnd?.batteryTempC, 1),
      f(r.batteryDeltaC, 1),
      r.error,
    ]);
  }
  return '${rows.map((r) => r.map(csvCell).join(',')).join('\r\n')}\r\n';
}

String benchmarkToJson(BenchmarkSession s) =>
    const JsonEncoder.withIndent('  ').convert(s.toMap());

/// Writes both files under the app documents folder, in benchmarks/. Nothing leaves the
/// device; the user copies them off with a file manager or adb.
class BenchmarkFileWriter {
  const BenchmarkFileWriter({this.directory});

  /// Overrides the target directory (tests).
  final Directory? directory;

  Future<List<File>> write(BenchmarkSession s) async {
    final base =
        directory ??
        Directory(
          '${(await getApplicationDocumentsDirectory()).path}/benchmarks',
        );
    await base.create(recursive: true);
    final stamp = s.startedAt.toIso8601String().replaceAll(
      RegExp(r'[:.]'),
      '-',
    );
    final name = 'stocklens-$stamp';
    final json = File('${base.path}/$name.json');
    final csv = File('${base.path}/$name.csv');
    await json.writeAsString(benchmarkToJson(s));
    await csv.writeAsString(benchmarkToCsv(s));
    return [json, csv];
  }
}
