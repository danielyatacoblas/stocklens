import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stocklens_bench/app/app.dart';
import 'package:stocklens_bench/app/app_state.dart';
import 'package:stocklens_bench/app/theme.dart';
import 'package:stocklens_bench/core/design/design.dart';
import 'package:stocklens_bench/domain/entities/shelf_scan.dart';
import 'package:stocklens_bench/infrastructure/fake/demo_store.dart';
import 'package:stocklens_bench/presentation/screens/history_screen.dart';
import 'package:stocklens_bench/presentation/screens/home_screen.dart';
import 'package:stocklens_bench/presentation/screens/onboarding_screen.dart';
import 'package:stocklens_bench/presentation/screens/scan_detail_screen.dart';
import 'package:stocklens_bench/presentation/shell/app_shell.dart';

import '../support/fakes.dart';

Widget _host(AppState? state, Widget child) {
  final app = MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: buildTheme(Brightness.light),
    home: Scaffold(body: child),
    onGenerateRoute: (s) => s.name == Routes.scanDetail
        ? MaterialPageRoute<void>(
            builder: (_) => ScanDetailScreen(scan: s.arguments! as ShelfScan),
          )
        : null,
  );
  return state == null ? app : AppScope(state: state, child: app);
}

void _phone(WidgetTester tester) {
  tester.view.physicalSize = const Size(411, 891);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

const _waterShelf = Shelf(
  id: 'w',
  name: 'Water & juice A2',
  aisle: 'Aisle 1',
  category: 'Beverages',
  planogram: {'bottle': 36, 'cup': 12},
);

ShelfScan _handBuilt({
  Map<String, int> counts = const {'bottle': 24, 'cup': 8},
}) => ShelfScan(
  id: 'hand-1',
  shelf: _waterShelf,
  takenAt: testNow.subtract(const Duration(hours: 1)),
  counts: counts,
  scanDuration: const Duration(milliseconds: 7400),
  accelerator: 'GPU',
);

void main() {
  group('HomeScreen', () {
    testWidgets('shows store, 3 weekly stats and recent scans', (tester) async {
      _phone(tester);
      final state = AppState(testDeps());
      await tester.pumpWidget(_host(state, const HomeScreen()));
      await tester.pumpAndSettle();

      expect(find.text(demoStoreName), findsOneWidget);
      expect(find.text('Good morning'), findsOneWidget);
      expect(find.text('Sample data'), findsOneWidget);
      expect(find.byType(StatTile), findsNWidgets(3));
      final week = state.scans.week(testNow);
      expect(find.text('${week.scans}'), findsWidgets);
      expect(find.text('${week.items}'), findsOneWidget);
      expect(find.byType(ScanCard), findsNWidgets(6));
      for (final s in state.scans.recent(limit: 6)) {
        expect(find.byKey(ValueKey('scan-card-${s.id}')), findsOneWidget);
      }
    });

    testWidgets('category chip filters shelves and scans', (tester) async {
      _phone(tester);
      final state = AppState(testDeps());
      await tester.pumpWidget(_host(state, const HomeScreen()));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('shelf-card-a1')), findsOneWidget);

      await tester.tap(find.text('Fruit'));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('shelf-card-f1')), findsOneWidget);
      expect(find.byKey(const ValueKey('shelf-card-a1')), findsNothing);
      final cards = tester.widgetList<ScanCard>(find.byType(ScanCard));
      expect(cards, isNotEmpty);
      expect(cards.every((c) => c.scan.shelf.category == 'Fruit'), isTrue);

      await tester.tap(find.text('All'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('shelf-card-a1')), findsOneWidget);
    });

    testWidgets('tapping a scan card opens its restock report', (tester) async {
      _phone(tester);
      final state = AppState(testDeps());
      await tester.pumpWidget(_host(state, const HomeScreen()));
      await tester.pumpAndSettle();

      final scan = state.scans.recent(limit: 1).single;
      final card = find.byKey(ValueKey('scan-card-${scan.id}'));
      await tester.ensureVisible(card);
      await tester.pumpAndSettle();
      await tester.tap(card);
      await tester.pumpAndSettle();

      expect(find.byType(ScanDetailScreen), findsOneWidget);
      expect(find.text(restockSentence(scan)), findsOneWidget);
    });

    testWidgets('shows an empty state with a call to action', (tester) async {
      _phone(tester);
      var scans = 0;
      final state = AppState(testDeps());
      state.scans.clearSamples();
      await tester.pumpWidget(_host(state, HomeScreen(onScan: () => scans++)));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('home-empty')), findsOneWidget);
      expect(find.byType(ScanCard), findsNothing);
      await tester.tap(find.text('Scan your first shelf'));
      expect(scans, 1);
    });

    testWidgets('new scans appear without a rebuild from outside', (
      tester,
    ) async {
      _phone(tester);
      final state = AppState(testDeps());
      state.scans.clearSamples();
      await tester.pumpWidget(_host(state, const HomeScreen()));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('home-empty')), findsOneWidget);

      state.scans.add(
        shelf: demoShelves.first,
        counts: const {'bottle': 30},
        scanDuration: const Duration(seconds: 6),
        accelerator: 'CPU',
        at: testNow,
      );
      await tester.pumpAndSettle();
      expect(find.byType(ScanCard), findsOneWidget);
      expect(find.text('Restock 18'), findsOneWidget);
    });
  });

  group('MonthCalendar', () {
    testWidgets('Monday-first grid, marks days and reports taps', (
      tester,
    ) async {
      DateTime? picked;
      await tester.pumpWidget(
        _host(
          null,
          MonthCalendar(
            month: DateTime(2026, 12),
            selected: DateTime(2026, 12, 3),
            today: DateTime(2026, 12, 3),
            marked: {DateTime(2026, 12, 2), DateTime(2026, 12, 5)},
            onSelect: (d) => picked = d,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 1 Dec 2026 is a Tuesday: the grid starts on Monday 30 Nov and ends on Sunday 3 Jan.
      expect(
        find.byKey(const ValueKey('calendar-day-2026-11-30')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('calendar-day-2027-1-3')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('calendar-day-2027-1-4')), findsNothing);

      double dotWidth(String key) => tester
          .getSize(
            find
                .descendant(
                  of: find.byKey(ValueKey(key)),
                  matching: find.byType(AnimatedContainer),
                )
                .last,
          )
          .width;
      expect(dotWidth('calendar-day-2026-12-2'), 5);
      expect(dotWidth('calendar-day-2026-12-5'), 5);
      expect(dotWidth('calendar-day-2026-12-4'), 0);

      await tester.tap(find.byKey(const ValueKey('calendar-day-2026-12-9')));
      expect(picked, DateTime(2026, 12, 9));
    });
  });

  group('HistoryScreen', () {
    testWidgets('defaults to today and shows the scans of a picked day', (
      tester,
    ) async {
      _phone(tester);
      final state = AppState(testDeps());
      await tester.pumpWidget(_host(state, const HistoryScreen()));
      await tester.pumpAndSettle();

      expect(find.text('December 2026'), findsOneWidget);
      expect(find.text(longDate(testNow)), findsOneWidget);
      final todays = state.scans.onDay(testNow);
      for (final s in todays) {
        expect(find.byKey(ValueKey('history-scan-${s.id}')), findsOneWidget);
      }

      final day = DateTime(2026, 12, 1);
      await tester.tap(find.byKey(const ValueKey('calendar-day-2026-12-1')));
      await tester.pumpAndSettle();

      final picked = state.scans.onDay(day);
      expect(picked, isNotEmpty);
      expect(find.text(longDate(day)), findsOneWidget);
      expect(find.byType(ScanCard), findsNWidgets(picked.length));
      for (final s in picked) {
        expect(find.byKey(ValueKey('history-scan-${s.id}')), findsOneWidget);
      }
    });

    testWidgets('previous month and an empty day', (tester) async {
      _phone(tester);
      final state = AppState(testDeps());
      await tester.pumpWidget(_host(state, const HistoryScreen()));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('history-prev')));
      await tester.pumpAndSettle();
      expect(find.text('November 2026'), findsOneWidget);

      // The sample data covers 21 days: early November has no scans.
      await tester.tap(find.byKey(const ValueKey('calendar-day-2026-11-2')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('history-empty')), findsOneWidget);
      expect(find.byType(ScanCard), findsNothing);
    });
  });

  group('ScanDetailScreen', () {
    testWidgets('per-product rows and the restock sentence', (tester) async {
      _phone(tester);
      await tester.pumpWidget(
        _host(null, ScanDetailScreen(scan: _handBuilt())),
      );
      await tester.pumpAndSettle();

      expect(find.text('Water & juice A2'), findsOneWidget);
      expect(find.byKey(const ValueKey('product-row-bottle')), findsOneWidget);
      expect(find.byKey(const ValueKey('product-row-cup')), findsOneWidget);
      expect(find.text('Restock 12'), findsOneWidget);
      expect(find.text('Restock 4'), findsOneWidget);
      expect(find.text('Bring 12 Bottles and 4 Cups.'), findsOneWidget);
      expect(
        find.text('32'),
        findsNWidgets(2),
      ); // big counter (counted up) + trend bar label
      expect(find.text('of 48 capacity'), findsOneWidget);
    });

    test('restock sentence lists, joins and handles a full shelf', () {
      expect(
        restockSentence(_handBuilt(counts: const {'bottle': 36, 'cup': 11})),
        'Bring 1 Cup.',
      );
      expect(
        restockSentence(_handBuilt(counts: const {'bottle': 36, 'cup': 12})),
        'Shelf is full: nothing to restock.',
      );
      final three = ShelfScan(
        id: 'x',
        shelf: demoShelves[2],
        takenAt: testNow,
        counts: const {'banana': 20, 'apple': 10, 'orange': 25},
        scanDuration: const Duration(seconds: 8),
        accelerator: 'NPU (HTP)',
      );
      expect(
        restockSentence(three),
        'Bring 20 Apples, 5 Oranges and 4 Bananas.',
      );
    });
  });

  group('OnboardingScreen', () {
    testWidgets('Next twice, then Get started opens the shell', (tester) async {
      _phone(tester);
      final state = AppState(
        testDeps(onboarding: const MemoryOnboardingStore(done: false)),
      );
      await tester.pumpWidget(StockLensApp(state: state));
      await tester.pumpAndSettle();

      expect(find.byType(OnboardingScreen), findsOneWidget);
      expect(find.text('Count a shelf in seconds'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('onboarding-next')));
      await tester.pumpAndSettle();
      expect(find.text('Private and offline'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('onboarding-next')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('onboarding-start')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('onboarding-start')));
      await tester.pumpAndSettle();

      expect(state.onboardingDone, isTrue);
      expect(find.byType(OnboardingScreen), findsNothing);
      expect(find.byType(AppShell), findsOneWidget);
    });

    testWidgets('Skip finishes right away', (tester) async {
      _phone(tester);
      final state = AppState(
        testDeps(onboarding: const MemoryOnboardingStore(done: false)),
      );
      await tester.pumpWidget(
        AppScope(state: state, child: _host(null, const OnboardingScreen())),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('onboarding-skip')));
      await tester.pump();
      expect(state.onboardingDone, isTrue);
    });
  });

  group('Layout', () {
    for (final size in const [Size(360, 800), Size(411, 891)]) {
      testWidgets(
        'no overflow at ${size.width.toInt()}x${size.height.toInt()}',
        (tester) async {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);
          final state = AppState(testDeps());
          final screens = <Widget>[
            const HomeScreen(),
            const HistoryScreen(),
            ScanDetailScreen(scan: state.scans.latestPerShelf().first),
            ScanDetailScreen(scan: _handBuilt()),
            const OnboardingScreen(),
          ];
          for (final screen in screens) {
            await tester.pumpWidget(_host(state, screen));
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
          }
        },
      );
    }
  });
}
