import 'dart:math' as math;

import '../../application/scan_repository.dart';
import '../../domain/entities/shelf_scan.dart';

/// Sample store used in demo mode and for the portfolio screenshots:
/// a neighbourhood minimarket with six shelves. Labels are the detector's
/// COCO labels, so a real scan of the same shelf lands in the same report.
const demoStoreName = 'Minimarket La Esquina';

const demoShelves = [
  Shelf(
    id: 'a1',
    name: 'Soft drinks A1',
    aisle: 'Aisle 1',
    category: 'Beverages',
    planogram: {'bottle': 48},
  ),
  Shelf(
    id: 'a2',
    name: 'Water & juice A2',
    aisle: 'Aisle 1',
    category: 'Beverages',
    planogram: {'bottle': 36, 'cup': 12},
  ),
  Shelf(
    id: 'f1',
    name: 'Fruit stand F1',
    aisle: 'Entrance',
    category: 'Fruit',
    planogram: {'banana': 24, 'apple': 30, 'orange': 30},
  ),
  Shelf(
    id: 'f2',
    name: 'Fresh produce F2',
    aisle: 'Entrance',
    category: 'Fruit',
    planogram: {'broccoli': 12, 'carrot': 20},
  ),
  Shelf(
    id: 'h1',
    name: 'Kitchenware H1',
    aisle: 'Aisle 3',
    category: 'Housewares',
    planogram: {'cup': 24, 'bowl': 16, 'wine glass': 12},
  ),
  Shelf(
    id: 'h2',
    name: 'Home & decor H2',
    aisle: 'Aisle 3',
    category: 'Housewares',
    planogram: {'vase': 10, 'clock': 6, 'book': 18},
  ),
];

/// Three weeks of plausible scans ending at [now]: mostly morning rounds,
/// fill rates drifting between 55 % and 100 %, deterministic for a given [now].
List<ShelfScan> demoScans(DateTime now, {int days = 21, int seed = 42}) {
  final rng = math.Random(seed);
  final scans = <ShelfScan>[];
  var id = 0;
  for (var d = days - 1; d >= 0; d--) {
    final day = dayOf(now).subtract(Duration(days: d));
    // Sundays are quieter; today only the shelves already done this morning.
    final shelvesToday = day.weekday == DateTime.sunday
        ? 2
        : 3 + rng.nextInt(3);
    final order = [...demoShelves]..shuffle(rng);
    for (var i = 0; i < shelvesToday && i < order.length; i++) {
      final shelf = order[i];
      final at = day.add(Duration(hours: 8 + i, minutes: rng.nextInt(50)));
      if (at.isAfter(now)) continue;
      final fill = 0.55 + rng.nextDouble() * 0.45;
      final counts = {
        for (final e in shelf.planogram.entries)
          e.key: (e.value * (fill + (rng.nextDouble() - 0.5) * 0.12))
              .round()
              .clamp(0, e.value),
      };
      final total = counts.values.fold(0, (a, b) => a + b);
      scans.add(
        ShelfScan(
          id: 'sample-${id++}',
          shelf: shelf,
          takenAt: at,
          counts: counts,
          // ~6-12 s per shelf: framing + a couple of seconds of counting.
          scanDuration: Duration(
            milliseconds: 5000 + total * 60 + rng.nextInt(3000),
          ),
          accelerator: const ['NPU (HTP)', 'GPU', 'GPU', 'CPU'][rng.nextInt(4)],
          isSample: true,
        ),
      );
    }
  }
  return scans;
}

ScanRepository demoRepository(DateTime now) =>
    ScanRepository(shelves: demoShelves, scans: demoScans(now));
