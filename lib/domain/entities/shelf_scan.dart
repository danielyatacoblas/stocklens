/// A shelf in the store, with its planogram (how many of each product it
/// should hold when full).
class Shelf {
  const Shelf({
    required this.id,
    required this.name,
    required this.aisle,
    required this.category,
    required this.planogram,
  });

  final String id;

  /// "Beverages A1".
  final String name;

  /// "Aisle 1".
  final String aisle;

  /// Filter chip group: "Beverages", "Fruit", "Housewares".
  final String category;

  /// Target count per detector label when the shelf is fully stocked.
  final Map<String, int> planogram;

  int get capacity => planogram.values.fold(0, (a, b) => a + b);
}

/// One counted shelf: what the camera saw at a moment in time.
class ShelfScan {
  const ShelfScan({
    required this.id,
    required this.shelf,
    required this.takenAt,
    required this.counts,
    required this.scanDuration,
    required this.accelerator,
    this.isSample = false,
  });

  final String id;
  final Shelf shelf;
  final DateTime takenAt;

  /// Count per detector label.
  final Map<String, int> counts;

  /// How long the scan took on the phone.
  final Duration scanDuration;

  /// Accelerator that ran the model ("NPU (HTP)", "GPU", "CPU").
  final String accelerator;

  /// Part of the bundled sample data, not a real count.
  final bool isSample;

  int get total => counts.values.fold(0, (a, b) => a + b);

  /// 0..1, counted vs planogram capacity.
  double get fillRate =>
      shelf.capacity == 0 ? 0 : (total / shelf.capacity).clamp(0.0, 1.0);

  /// Units to restock per label (planogram minus counted, never negative).
  Map<String, int> get missing => {
    for (final e in shelf.planogram.entries)
      if ((counts[e.key] ?? 0) < e.value) e.key: e.value - (counts[e.key] ?? 0),
  };

  int get missingTotal => missing.values.fold(0, (a, b) => a + b);

  /// Estimated time saved vs counting by hand (see [manualSecondsPerItem]).
  Duration get timeSaved {
    final manualMs = (total * manualSecondsPerItem * 1000).round();
    final saved = manualMs - scanDuration.inMilliseconds;
    return Duration(milliseconds: saved < 0 ? 0 : saved);
  }
}

/// Assumption used for the "time saved" estimate: a stocker counting and
/// noting one item by hand. Shown in the app as an estimate, not a measure.
const manualSecondsPerItem = 2.5;
