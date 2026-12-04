import 'package:flutter_test/flutter_test.dart';
import 'package:stocklens_bench/application/scan_repository.dart';
import 'package:stocklens_bench/domain/entities/shelf_scan.dart';
import 'package:stocklens_bench/infrastructure/fake/demo_store.dart';

void main() {
  final now = DateTime(2026, 12, 3, 12);
  const shelf = Shelf(
    id: 'x',
    name: 'Test shelf',
    aisle: 'Aisle 9',
    category: 'Beverages',
    planogram: {'bottle': 10, 'cup': 5},
  );

  group('ShelfScan', () {
    final scan = ShelfScan(
      id: '1',
      shelf: shelf,
      takenAt: now,
      counts: const {'bottle': 7, 'cup': 6},
      scanDuration: const Duration(seconds: 8),
      accelerator: 'GPU',
    );

    test('totals, fill rate and restock list', () {
      expect(scan.total, 13);
      expect(scan.fillRate, closeTo(13 / 15, 1e-9));
      expect(scan.missing, {
        'bottle': 3,
      }, reason: 'over-stocked cups are not negative');
      expect(scan.missingTotal, 3);
    });

    test('time saved vs manual count, never negative', () {
      // 13 items x 2.5 s = 32.5 s by hand, 8 s with the phone.
      expect(scan.timeSaved, const Duration(milliseconds: 24500));
      final slow = ShelfScan(
        id: '2',
        shelf: shelf,
        takenAt: now,
        counts: const {'bottle': 1},
        scanDuration: const Duration(seconds: 30),
        accelerator: 'CPU',
      );
      expect(slow.timeSaved, Duration.zero);
    });
  });

  group('ScanRepository', () {
    test('add keeps newest first and notifies', () {
      final repo = ScanRepository(shelves: [shelf]);
      var notified = 0;
      repo.addListener(() => notified++);
      repo.add(
        shelf: shelf,
        counts: {'bottle': 1},
        scanDuration: Duration.zero,
        accelerator: 'CPU',
        at: now,
      );
      repo.add(
        shelf: shelf,
        counts: {'bottle': 2},
        scanDuration: Duration.zero,
        accelerator: 'CPU',
        at: now.add(const Duration(hours: 1)),
      );
      expect(repo.scans.first.total, 2);
      expect(notified, 2);
      expect(repo.historyOf('x'), hasLength(2));
      expect(repo.latestPerShelf().single.total, 2);
    });

    test('days, filters and week summary on the demo store', () {
      final repo = demoRepository(now);
      expect(repo.hasSampleData, isTrue);
      expect(repo.categories, ['Beverages', 'Fruit', 'Housewares']);
      expect(repo.scans.every((s) => !s.takenAt.isAfter(now)), isTrue);
      expect(repo.scanDays.length, greaterThanOrEqualTo(20));
      expect(
        repo
            .recent(category: 'Fruit')
            .every((s) => s.shelf.category == 'Fruit'),
        isTrue,
      );
      expect(repo.onDay(now.subtract(const Duration(days: 1))), isNotEmpty);
      final w = repo.week(now);
      expect(w.scans, greaterThan(10));
      expect(w.items, greaterThan(200));
      expect(w.timeSaved, greaterThan(const Duration(minutes: 10)));
      expect(repo.latestPerShelf(), hasLength(demoShelves.length));
      repo.clearSamples();
      expect(repo.scans, isEmpty);
    });

    test('demo data is deterministic and within the planogram', () {
      final a = demoScans(now);
      final b = demoScans(now);
      expect(a.map((s) => s.total), b.map((s) => s.total));
      for (final s in a) {
        for (final e in s.counts.entries) {
          expect(e.value, inInclusiveRange(0, s.shelf.planogram[e.key]!));
        }
      }
    });
  });
}
