// Shared end-to-end flow:
// Store -> Scan shelf -> Save scan -> Shelf report -> Benchmark (10 s) -> Results.
// Used by test/widget/app_flow_test.dart and integration_test/app_flow_test.dart.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stocklens_bench/app/app.dart';
import 'package:stocklens_bench/app/app_state.dart';
import 'package:stocklens_bench/infrastructure/fake/demo_store.dart';
import 'package:stocklens_bench/presentation/screens/scan_detail_screen.dart';
import 'package:stocklens_bench/presentation/widgets/results_table.dart';

/// Pumps in small steps: screens with running timers never settle.
Future<void> pumpFor(
  WidgetTester tester,
  Duration total, {
  Duration step = const Duration(milliseconds: 100),
}) async {
  for (var e = Duration.zero; e < total; e += step) {
    await tester.pump(step);
  }
}

Future<void> tapAndWait(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pump();
  await tester.tap(f);
  await pumpFor(tester, const Duration(milliseconds: 600));
}

String countOf(WidgetTester tester, String label) =>
    tester.widget<Text>(find.byKey(ValueKey('count-$label'))).data!;

Future<void> runAppFlow(WidgetTester tester, AppState state) async {
  await tester.pumpWidget(
    StockLensApp(state: state, themeMode: ThemeMode.light),
  );
  await pumpFor(tester, const Duration(milliseconds: 800));

  // Store dashboard with the sample store.
  expect(find.text(demoStoreName), findsOneWidget);
  expect(find.text('Sample data'), findsOneWidget);
  expect(find.text('Simulated engine'), findsOneWidget);
  final scansBefore = state.scans.scans.length;

  // Scan: demo detector on the still source -> 5 bottle, 3 cup, 1 bowl.
  await tapAndWait(tester, find.byKey(const ValueKey('scan-fab')));
  await pumpFor(tester, const Duration(seconds: 1));
  expect(countOf(tester, 'bottle'), '5');
  expect(countOf(tester, 'cup'), '3');
  expect(countOf(tester, 'bowl'), '1');
  expect(countOf(tester, 'total'), '9');
  expect(
    find.textContaining('Using still test frames', skipOffstage: false),
    findsOneWidget,
  );
  expect(
    find.textContaining('Skipped NPU', skipOffstage: false),
    findsOneWidget,
  );

  // Save it to a shelf -> shelf report.
  await tapAndWait(tester, find.byKey(const ValueKey('count-save')));
  await tapAndWait(tester, find.byKey(const ValueKey('save-shelf-a2')));
  await pumpFor(tester, const Duration(milliseconds: 800));
  expect(find.byType(ScanDetailScreen), findsOneWidget);
  expect(state.scans.scans.length, scansBefore + 1);
  final saved = state.scans.scans.first;
  expect(saved.shelf.id, 'a2');
  expect(saved.counts, {'bottle': 5, 'cup': 3, 'bowl': 1});
  expect(find.byKey(const ValueKey('restock-sentence')), findsOneWidget);
  await tapAndWait(tester, find.byKey(const ValueKey('detail-back')));

  // Benchmark tab: 10 s on the fake clock, then results.
  await tapAndWait(tester, find.byIcon(Icons.speed_outlined));
  await tapAndWait(tester, find.text('10 s').hitTestable());
  expect(state.settings.benchmarkDuration, const Duration(seconds: 10));
  await tapAndWait(tester, find.byKey(const ValueKey('bench-start')));
  await pumpFor(tester, const Duration(seconds: 1));
  expect(state.lastSession, isNotNull);
  expect(state.lastSession!.runs, hasLength(2)); // CPU + GPU (no NPU on Tensor)
  await tapAndWait(tester, find.byKey(const ValueKey('bench-results')));
  expect(find.byType(ResultsTable), findsOneWidget);
  expect(find.text('manual'), findsWidgets);

  // Back to the tabs, then to the store.
  tester.state<NavigatorState>(find.byType(Navigator).first).pop();
  await pumpFor(tester, const Duration(milliseconds: 600));
  await tapAndWait(tester, find.byIcon(Icons.storefront_outlined));
  expect(find.text(demoStoreName), findsOneWidget);
}
