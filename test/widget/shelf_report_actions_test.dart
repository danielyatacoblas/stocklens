import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stocklens_bench/app/app_state.dart';
import 'package:stocklens_bench/app/theme.dart';
import 'package:stocklens_bench/domain/entities/shelf_scan.dart';
import 'package:stocklens_bench/infrastructure/export/shelf_report_export.dart';
import 'package:stocklens_bench/presentation/screens/scan_detail_screen.dart';

import '../support/fakes.dart';

const _shelf = Shelf(
  id: 'w',
  name: 'Water & juice A2',
  aisle: 'Aisle 1',
  category: 'Beverages',
  planogram: {'bottle': 36, 'cup': 12},
);

final _scan = ShelfScan(
  id: 'hand-1',
  shelf: _shelf,
  takenAt: DateTime(2026, 12, 3, 10, 30),
  counts: const {'bottle': 24, 'cup': 8},
  scanDuration: const Duration(milliseconds: 7400),
  accelerator: 'GPU',
);

Future<void> _pump(
  WidgetTester tester,
  AppState state, {
  Brightness brightness = Brightness.light,
}) async {
  tester.view.physicalSize = const Size(411, 891);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    AppScope(
      state: state,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildTheme(brightness),
        home: ScanDetailScreen(scan: _scan),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  test('clipboard text: sentence, then one line per missing product', () {
    expect(
      restockClipboardText(_scan),
      'Bring 12 Bottles and 4 Cups.\n- Bottle: 12\n- Cup: 4',
    );
  });

  testWidgets('Copy list puts the restock list on the clipboard', (
    tester,
  ) async {
    final calls = <MethodCall>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        calls.add(call);
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    await _pump(tester, AppState(testDeps()));

    await tester.tap(find.byKey(const ValueKey('restock-copy')));
    await tester.pump();

    final set = calls.where((c) => c.method == 'Clipboard.setData').toList();
    expect(set, hasLength(1));
    expect(
      (set.single.arguments as Map)['text'],
      'Bring 12 Bottles and 4 Cups.\n- Bottle: 12\n- Cup: 4',
    );
    expect(find.text('Restock list copied'), findsOneWidget);
  });

  testWidgets('Export CSV saves through the injected writer', (tester) async {
    final writer = FakeShelfReportWriter(folder: '/docs/reports');
    await _pump(tester, AppState(testDeps(reportWriter: writer)));

    await tester.tap(find.byKey(const ValueKey('restock-export')));
    await tester.pump();

    expect(writer.saved, hasLength(1));
    expect(
      writer.saved.single,
      shelfScanCsv(_scan, productName: (l) => l == 'cup' ? 'Cups' : 'Bottles'),
    );
    expect(
      find.text(
        'Report saved to /docs/reports/stocklens-water-juice-a2-20261203-1030.csv',
      ),
      findsOneWidget,
    );
  });

  testWidgets('actions have labels, tooltips and 48 dp targets', (
    tester,
  ) async {
    for (final b in Brightness.values) {
      final handle = tester.ensureSemantics();
      await _pump(tester, AppState(testDeps()), brightness: b);
      for (final (key, label) in const [
        ('restock-copy', 'Copy the restock list to the clipboard'),
        ('restock-export', 'Save this scan as a CSV file'),
      ]) {
        final f = find.byKey(ValueKey(key));
        final size = tester.getSize(
          find.descendant(of: f, matching: find.byType(OutlinedButton)),
        );
        expect(size.height, greaterThanOrEqualTo(48));
        expect(size.width, greaterThanOrEqualTo(48));
        expect(
          find.descendant(
            of: f,
            matching: find.byWidgetPredicate(
              (w) => w is Tooltip && w.message == label,
            ),
          ),
          findsOneWidget,
        );
        expect(find.bySemanticsLabel(label), findsOneWidget);
      }
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      expect(tester.takeException(), isNull);
      handle.dispose();
    }
  });
}
