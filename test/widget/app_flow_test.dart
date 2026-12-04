import 'package:flutter_test/flutter_test.dart';
import 'package:stocklens_bench/app/app_state.dart';

import '../support/fakes.dart';
import 'app_flow_steps.dart';

void main() {
  testWidgets('Store -> Scan -> Save -> Report -> Benchmark 10 s -> Results', (
    tester,
  ) async {
    await runAppFlow(tester, AppState(testDeps()));
  });
}
