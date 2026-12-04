import 'package:flutter_test/flutter_test.dart';
import 'package:stocklens_bench/main.dart';

void main() {
  testWidgets('scaffold renders', (tester) async {
    await tester.pumpWidget(const StockLensScaffold());
    expect(find.text('StockLens'), findsOneWidget);
  });
}
