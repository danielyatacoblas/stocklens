import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stocklens_bench/core/design/app_theme.dart';
import 'package:stocklens_bench/core/design/components/surfaces.dart';

double _contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

void main() {
  for (final brightness in Brightness.values) {
    testWidgets('header eyebrow, title and subtitle meet AA '
        '(${brightness.name})', (tester) async {
      final theme = buildAppTheme(brightness);
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: const Scaffold(
            body: BrandHeader(
              eyebrow: 'Good morning',
              title: 'Minimarket La Esquina',
              subtitle: 'Friday, 4 December',
            ),
          ),
        ),
      );

      final header = theme.extension<BrandColors>()!.header;
      final texts = tester.widgetList<Text>(
        find.descendant(
          of: find.byType(BrandHeader),
          matching: find.byType(Text),
        ),
      );
      expect(texts, hasLength(3));
      for (final text in texts) {
        final fg = Color.alphaBlend(text.style!.color!, header);
        expect(
          _contrast(fg, header),
          greaterThanOrEqualTo(4.5),
          reason: '"${text.data}"',
        );
      }
    });
  }
}
