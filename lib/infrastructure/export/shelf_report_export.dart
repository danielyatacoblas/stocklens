import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../../domain/entities/shelf_scan.dart';
import 'result_exporter.dart' show csvCell;

/// Columns of a shelf report, in this order.
const shelfCsvHeader = [
  'shelf',
  'aisle',
  'scanned_at',
  'product',
  'counted',
  'capacity',
  'missing',
];

/// Product column value of the last row, which sums the shelf.
const shelfCsvTotalLabel = 'Total';

String _asIs(String label) => label;

/// Restock report of one scan as CSV: a header, one row per product (the
/// planogram first, in its order, then products counted but not planned),
/// and a total row. RFC 4180 quoting, CRLF line ends.
///
/// [productName] turns a detector label into the name staff read ("Bottles");
/// the raw label is used when omitted. "capacity" is the planogram target and
/// stays empty for products outside the planogram; "missing" is never
/// negative.
String shelfScanCsv(
  ShelfScan scan, {
  String Function(String label) productName = _asIs,
}) {
  final shelf = scan.shelf;
  final at = scan.takenAt.toIso8601String();
  final labels = [
    ...shelf.planogram.keys,
    for (final l in scan.counts.keys)
      if (!shelf.planogram.containsKey(l)) l,
  ];
  final rows = <List<Object?>>[shelfCsvHeader];
  for (final l in labels) {
    final counted = scan.counts[l] ?? 0;
    final target = shelf.planogram[l];
    final missing = target == null || counted >= target ? 0 : target - counted;
    rows.add([
      shelf.name,
      shelf.aisle,
      at,
      productName(l),
      counted,
      target,
      missing,
    ]);
  }
  rows.add([
    shelf.name,
    shelf.aisle,
    at,
    shelfCsvTotalLabel,
    scan.total,
    shelf.capacity,
    scan.missingTotal,
  ]);
  return '${rows.map((r) => r.map(csvCell).join(',')).join('\r\n')}\r\n';
}

/// "Water & juice A2" -> "water-juice-a2". Falls back to [fallback] when the
/// name has no letters or digits.
String shelfSlug(String name, {String fallback = 'shelf'}) {
  final slug = name
      .toLowerCase()
      .replaceAll(RegExp('[^a-z0-9]+'), '-')
      .replaceAll(RegExp(r'^-+|-+$'), '');
  return slug.isEmpty ? fallback : slug;
}

/// `stocklens-<shelf-slug>-<yyyyMMdd-HHmm>.csv`, stamped with the scan time.
String shelfReportFileName(ShelfScan scan) {
  String two(int v) => v.toString().padLeft(2, '0');
  final t = scan.takenAt;
  final stamp =
      '${t.year.toString().padLeft(4, '0')}${two(t.month)}${two(t.day)}'
      '-${two(t.hour)}${two(t.minute)}';
  final slug = shelfSlug(scan.shelf.name, fallback: shelfSlug(scan.shelf.id));
  return 'stocklens-$slug-$stamp.csv';
}

/// Saves a shelf report under the app documents folder, in reports/. Nothing
/// leaves the device; the user copies it off with a file manager or adb.
class ShelfReportWriter {
  const ShelfReportWriter({this.directory});

  /// Overrides the target directory (tests).
  final Directory? directory;

  Future<File> write(
    ShelfScan scan, {
    String Function(String label) productName = _asIs,
  }) async {
    final base =
        directory ??
        Directory('${(await getApplicationDocumentsDirectory()).path}/reports');
    await base.create(recursive: true);
    final file = File('${base.path}/${shelfReportFileName(scan)}');
    await file.writeAsString(shelfScanCsv(scan, productName: productName));
    return file;
  }
}
