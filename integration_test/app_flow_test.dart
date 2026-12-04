// Store -> Scan -> Save -> Report -> Benchmark (10 s) on a device or emulator, with the demo
// engine on a fake clock and still frames instead of the camera.
// Run: flutter test integration_test/app_flow_test.dart -d <device>
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:stocklens_bench/app/app_state.dart';

import '../test/support/fakes.dart';
import '../test/widget/app_flow_steps.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Store -> Scan -> Report -> Benchmark 10 s', (tester) async {
    await runAppFlow(tester, AppState(testDeps()));
  });
}
