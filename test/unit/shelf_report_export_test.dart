import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:stocklens_bench/domain/entities/shelf_scan.dart';
import 'package:stocklens_bench/infrastructure/export/shelf_report_export.dart';

const _shelf = Shelf(
  id: 'w',
  name: 'Water & juice A2',
  aisle: 'Aisle 1',
  category: 'Beverages',
  planogram: {'bottle': 36, 'cup': 12},
);

ShelfScan _scan({
  Shelf shelf = _shelf,
  Map<String, int> counts = const {'bottle': 24, 'cup': 8},
}) => ShelfScan(
  id: 's1',
  shelf: shelf,
  takenAt: DateTime(2026, 12, 3, 9, 5, 7),
  counts: counts,
  scanDuration: const Duration(seconds: 7),
  accelerator: 'GPU',
);

List<List<String>> _rows(String csv) {
  expect(csv, endsWith('\r\n'));
  return [
    for (final l in csv.substring(0, csv.length - 2).split('\r\n'))
      l.split(','),
  ];
}

void main() {
  test('header, one row per product, then a total row', () {
    final rows = _rows(shelfScanCsv(_scan()));
    expect(rows.first, shelfCsvHeader);
    expect(shelfCsvHeader, [
      'shelf',
      'aisle',
      'scanned_at',
      'product',
      'counted',
      'capacity',
      'missing',
    ]);
    expect(rows, hasLength(4));
    expect(rows[1], [
      'Water & juice A2',
      'Aisle 1',
      '2026-12-03T09:05:07.000',
      'bottle',
      '24',
      '36',
      '12',
    ]);
    expect(rows[2].sublist(3), ['cup', '8', '12', '4']);
    expect(rows[3].sublist(3), [shelfCsvTotalLabel, '32', '48', '16']);
  });

  test('scanned_at is ISO 8601 and parses back to the scan time', () {
    final scan = _scan();
    final at = _rows(shelfScanCsv(scan))[1][2];
    expect(DateTime.parse(at), scan.takenAt);
  });

  test('missing is never negative; extra products have no capacity', () {
    final rows = _rows(
      shelfScanCsv(_scan(counts: const {'bottle': 40, 'cup': 12, 'vase': 2})),
    );
    expect(rows.map((r) => r[3]).skip(1), ['bottle', 'cup', 'vase', 'Total']);
    for (final r in rows.skip(1)) {
      expect(int.parse(r[6]), greaterThanOrEqualTo(0));
    }
    expect(rows[1].sublist(4), ['40', '36', '0']);
    expect(rows[3].sublist(4), ['2', '', '0']);
    expect(rows[4].sublist(4), ['54', '48', '0']);
  });

  test('quotes commas, quotes and line breaks like the benchmark CSV', () {
    const shelf = Shelf(
      id: 'q',
      name: 'Snacks, "big" bags',
      aisle: 'Aisle\n4',
      category: 'Snacks',
      planogram: {'book': 3},
    );
    final csv = shelfScanCsv(
      _scan(shelf: shelf, counts: const {'book': 1}),
      productName: (l) => 'Book, paperback',
    );
    final lines = csv.split('\r\n');
    expect(
      lines[1],
      '"Snacks, ""big"" bags","Aisle\n4",2026-12-03T09:05:07.000,'
      '"Book, paperback",1,3,2',
    );
  });

  test('product names come from the mapper, in planogram order', () {
    final csv = shelfScanCsv(
      _scan(),
      productName: (l) => l == 'cup' ? 'Cups' : 'Bottles',
    );
    final rows = _rows(csv);
    expect(rows[1][3], 'Bottles');
    expect(rows[2][3], 'Cups');
  });

  test('file name: slug of the shelf name and minute stamp', () {
    expect(
      shelfReportFileName(_scan()),
      'stocklens-water-juice-a2-20261203-0905.csv',
    );
    expect(shelfSlug('  ¡Fruta!  '), 'fruta');
    expect(shelfSlug('***', fallback: 'x'), 'x');
  });

  test('writer saves the CSV in the given directory', () async {
    final dir = Directory.systemTemp.createTempSync('stocklens-report');
    addTearDown(() => dir.deleteSync(recursive: true));
    final file = await ShelfReportWriter(directory: dir).write(_scan());
    expect(file.path, endsWith('stocklens-water-juice-a2-20261203-0905.csv'));
    expect(file.parent.path, dir.path);
    expect(await file.readAsString(), shelfScanCsv(_scan()));
  });
}
