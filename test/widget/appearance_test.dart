import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stocklens_bench/app/app.dart';
import 'package:stocklens_bench/app/app_state.dart';

import '../support/fakes.dart';

class RecordingPrefs implements PreferencesStore {
  RecordingPrefs([this.initial = const {}]);

  final Map<String, Object?> initial;
  final writes = <Map<String, Object>>[];

  @override
  Future<Map<String, Object?>> read() async => initial;

  @override
  Future<void> write(Map<String, Object> values) async => writes.add(values);
}

Brightness appBrightness(WidgetTester tester) =>
    Theme.of(tester.element(find.byType(Scaffold).first)).brightness;

void main() {
  testWidgets('default follows the system brightness', (tester) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    final state = AppState(testDeps());
    await state.loadPreferences();
    expect(state.settings.themeMode, ThemeMode.system);
    await tester.pumpWidget(StockLensApp(state: state));
    await tester.pumpAndSettle();
    expect(appBrightness(tester), Brightness.dark);
  });

  testWidgets('choosing Dark switches the theme and saves it', (tester) async {
    final prefs = RecordingPrefs();
    final state = AppState(testDeps(preferences: prefs));
    await state.loadPreferences();
    await tester.pumpWidget(StockLensApp(state: state));
    await tester.pumpAndSettle();
    expect(appBrightness(tester), Brightness.light);

    await tester.tap(find.byIcon(Icons.tune_outlined));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('theme-dark')));
    await tester.pumpAndSettle();

    expect(state.settings.themeMode, ThemeMode.dark);
    expect(appBrightness(tester), Brightness.dark);
    expect(prefs.writes.last, {'themeMode': 'dark'});
  });

  test('saved preference is restored on launch', () async {
    final state = AppState(
      testDeps(preferences: RecordingPrefs({'themeMode': 'light'})),
    );
    await state.loadPreferences();
    expect(state.settings.themeMode, ThemeMode.light);
  });

  test('unknown saved values are ignored', () async {
    final state = AppState(
      testDeps(preferences: RecordingPrefs({'themeMode': 'sepia'})),
    );
    await state.loadPreferences();
    expect(state.settings.themeMode, ThemeMode.system);
  });
}
