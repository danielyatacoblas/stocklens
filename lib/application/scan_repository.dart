import 'package:flutter/foundation.dart';

import '../domain/entities/shelf_scan.dart';

/// In-memory store of shelves and scans. Nothing is persisted or uploaded:
/// a real deployment would add local storage behind this same API.
class ScanRepository extends ChangeNotifier {
  ScanRepository({
    List<Shelf> shelves = const [],
    List<ShelfScan> scans = const [],
  }) : _shelves = [...shelves],
       _scans = [...scans]..sort(_newestFirst);

  final List<Shelf> _shelves;
  final List<ShelfScan> _scans;
  int _nextId = 1;

  static int _newestFirst(ShelfScan a, ShelfScan b) =>
      b.takenAt.compareTo(a.takenAt);

  List<Shelf> get shelves => List.unmodifiable(_shelves);

  /// Newest first.
  List<ShelfScan> get scans => List.unmodifiable(_scans);

  bool get hasSampleData => _scans.any((s) => s.isSample);

  List<String> get categories =>
      {for (final s in _shelves) s.category}.toList();

  ShelfScan add({
    required Shelf shelf,
    required Map<String, int> counts,
    required Duration scanDuration,
    required String accelerator,
    DateTime? at,
  }) {
    final scan = ShelfScan(
      id: 'scan-${_nextId++}',
      shelf: shelf,
      takenAt: at ?? DateTime.now(),
      counts: Map.unmodifiable(counts),
      scanDuration: scanDuration,
      accelerator: accelerator,
    );
    _scans
      ..add(scan)
      ..sort(_newestFirst);
    notifyListeners();
    return scan;
  }

  void clearSamples() {
    _scans.removeWhere((s) => s.isSample);
    notifyListeners();
  }

  /// Scans in [category] (null = all), newest first.
  List<ShelfScan> recent({String? category, int limit = 20}) => _scans
      .where((s) => category == null || s.shelf.category == category)
      .take(limit)
      .toList();

  List<ShelfScan> onDay(DateTime day) =>
      _scans.where((s) => isSameDay(s.takenAt, day)).toList();

  /// Days (midnight) that have at least one scan.
  Set<DateTime> get scanDays => {for (final s in _scans) dayOf(s.takenAt)};

  /// Latest scan per shelf, in shelf order: the "shelf report".
  List<ShelfScan> latestPerShelf() => [
    for (final shelf in _shelves)
      ?_scans.where((s) => s.shelf.id == shelf.id).firstOrNull,
  ];

  List<ShelfScan> historyOf(String shelfId) =>
      _scans.where((s) => s.shelf.id == shelfId).toList();

  /// Totals over the 7 days ending at [now].
  WeekSummary week(DateTime now) {
    final from = dayOf(now).subtract(const Duration(days: 6));
    final inWeek = _scans.where(
      (s) => !s.takenAt.isBefore(from) && !s.takenAt.isAfter(now),
    );
    var items = 0;
    var saved = Duration.zero;
    var scans = 0;
    for (final s in inWeek) {
      scans++;
      items += s.total;
      saved += s.timeSaved;
    }
    return WeekSummary(scans: scans, items: items, timeSaved: saved);
  }
}

class WeekSummary {
  const WeekSummary({
    required this.scans,
    required this.items,
    required this.timeSaved,
  });

  final int scans;
  final int items;
  final Duration timeSaved;
}

DateTime dayOf(DateTime t) => DateTime(t.year, t.month, t.day);

bool isSameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;
