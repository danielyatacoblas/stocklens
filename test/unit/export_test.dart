import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:stocklens_bench/domain/accelerator.dart';
import 'package:stocklens_bench/domain/entities/benchmark_run.dart';
import 'package:stocklens_bench/infrastructure/export/result_exporter.dart';

import '../support/sample_session.dart';

void main() {
  test('CSV: header plus one row per run, stable columns', () {
    final csv = benchmarkToCsv(sampleSession());
    final lines = csv.trim().split('\r\n');
    expect(lines, hasLength(4));
    expect(lines.first.split(','), csvHeader);
    final gpu = lines[2].split(',');
    expect(gpu[csvHeader.indexOf('requested')], 'gpu');
    expect(gpu[csvHeader.indexOf('active')], 'gpu');
    expect(gpu[csvHeader.indexOf('effective')], 'gpu+cpu');
    expect(gpu[csvHeader.indexOf('p50_ms')], '15.70');
    expect(gpu[csvHeader.indexOf('fps')], '61.5');
    expect(gpu[csvHeader.indexOf('parity_deviation_pct')], '0.040');
    expect(gpu[csvHeader.indexOf('battery_delta_c')], '1.4');
  });

  test('CSV quotes fields with commas and quotes', () {
    final s = sampleSession();
    final failed = BenchmarkSession(
      device: s.device,
      appVersion: s.appVersion,
      modelName: 'model, "v2"',
      inputName: s.inputName,
      warmup: s.warmup,
      duration: s.duration,
      startedAt: s.startedAt,
      runs: [
        BenchmarkRun(
          requested: AcceleratorKind.npu,
          engine: null,
          startedAt: s.startedAt,
          measuredFor: Duration.zero,
          total: LatencyStats.empty,
          inference: LatencyStats.empty,
          fps: 0,
          frames: 0,
          thermal: const [],
          error: 'no runtime, sorry',
        ),
      ],
    );
    final row = benchmarkToCsv(failed).trim().split('\r\n')[1];
    expect(row, contains('"model, ""v2"""'));
    expect(row, endsWith('"no runtime, sorry"'));
  });

  test('JSON carries schema, device and every run', () {
    final m =
        jsonDecode(benchmarkToJson(sampleSession())) as Map<String, dynamic>;
    expect(m['schema'], 'stocklens-bench/1');
    expect((m['device'] as Map)['soc'], 'QTI SM8550');
    expect(m['runs'], hasLength(3));
    final npu = (m['runs'] as List)[2] as Map;
    expect((npu['engine'] as Map)['effective'], ['npu', 'cpu']);
    expect((npu['total'] as Map)['p95Ms'], 9.6);
    expect(npu['thermal'], hasLength(2));
  });

  test('writer creates both files', () async {
    final dir = Directory.systemTemp.createTempSync('stocklens_export');
    addTearDown(() => dir.deleteSync(recursive: true));
    final files = await BenchmarkFileWriter(directory: dir)
        .write(sampleSession());
    expect(files.map((f) => f.path.split('.').last), ['json', 'csv']);
    expect(files.every((f) => f.existsSync()), isTrue);
    expect(files.first.path, contains('stocklens-2026-12-03T10-00-00'));
  });
}
