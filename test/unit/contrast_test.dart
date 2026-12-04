import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stocklens_bench/core/design/app_theme.dart';

/// WCAG 2.x contrast ratio between two opaque colors.
double contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

void main() {
  for (final brightness in Brightness.values) {
    group('AA contrast, ${brightness.name} theme', () {
      final theme = buildAppTheme(brightness);
      final scheme = theme.colorScheme;
      final c = theme.extension<BrandColors>()!;
      final bg = theme.scaffoldBackgroundColor;

      final textPairs = <String, (Color, Color)>{
        'body text on background': (scheme.onSurface, bg),
        'body text on cards': (scheme.onSurface, c.card),
        'secondary text on cards': (c.inkSoft, c.card),
        'secondary text on background': (c.inkSoft, bg),
        'header text on header': (c.headerInk, c.header),
        'button label on primary': (scheme.onPrimary, scheme.primary),
        'primary as text on cards': (scheme.primary, c.card),
        'chip label on accent': (c.accentInk, c.accent),
        'success text on cards': (c.success, c.card),
        'warning text on cards': (c.warning, c.card),
        'danger text on cards': (c.danger, c.card),
      };
      for (final e in textPairs.entries) {
        test('${e.key} >= 4.5:1', () {
          final (fg, back) = e.value;
          expect(contrast(fg, back), greaterThanOrEqualTo(4.5));
        });
      }
    });
  }
}
