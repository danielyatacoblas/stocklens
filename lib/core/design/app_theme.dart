import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

/// Extra brand colors that Material's ColorScheme has no slot for.
@immutable
class BrandColors extends ThemeExtension<BrandColors> {
  const BrandColors({
    required this.header,
    required this.headerInk,
    required this.accent,
    required this.accentInk,
    required this.card,
    required this.line,
    required this.inkSoft,
    required this.success,
    required this.warning,
    required this.danger,
  });

  static const light = BrandColors(
    header: Brand.tealDeep,
    headerInk: Colors.white,
    accent: Brand.yellow,
    accentInk: Brand.ink,
    card: Brand.surface,
    line: Brand.line,
    inkSoft: Brand.inkSoft,
    success: Brand.success,
    warning: Brand.warning,
    danger: Brand.danger,
  );

  static const dark = BrandColors(
    header: Brand.tealDark,
    headerInk: Colors.white,
    accent: Brand.yellow,
    accentInk: Brand.ink,
    card: Brand.surfaceDark,
    line: Brand.lineDark,
    inkSoft: Brand.inkSoftDark,
    success: Color(0xFF3DD68C),
    warning: Color(0xFFFBBF24),
    danger: Color(0xFFFF6B6F),
  );

  final Color header;
  final Color headerInk;
  final Color accent;
  final Color accentInk;
  final Color card;
  final Color line;
  final Color inkSoft;
  final Color success;
  final Color warning;
  final Color danger;

  static BrandColors of(BuildContext context) =>
      Theme.of(context).extension<BrandColors>() ?? light;

  @override
  BrandColors copyWith() => this;

  @override
  BrandColors lerp(BrandColors? other, double t) =>
      t < 0.5 ? this : (other ?? this);
}

/// Builds the app theme from the tokens.
///
/// [brandFonts] uses Manrope through `google_fonts`, loaded from the bundled
/// assets/fonts (runtime fetching is off in main.dart). Tests keep the test
/// font so goldens do not depend on font loading.
ThemeData buildAppTheme(Brightness brightness, {bool brandFonts = false}) {
  final dark = brightness == Brightness.dark;
  final scheme =
      ColorScheme.fromSeed(
        seedColor: Brand.teal,
        brightness: brightness,
      ).copyWith(
        primary: dark ? const Color(0xFF3CC3CF) : Brand.tealDeep,
        onPrimary: dark ? Brand.ink : Colors.white,
        secondary: Brand.yellow,
        onSecondary: Brand.ink,
        surface: dark ? Brand.surfaceDark : Brand.surface,
        onSurface: dark ? Brand.inkDark : Brand.ink,
        onSurfaceVariant: dark ? Brand.inkSoftDark : Brand.inkSoft,
        outlineVariant: dark ? Brand.lineDark : Brand.line,
        error: Brand.danger,
      );

  final base = ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    scaffoldBackgroundColor: dark ? Brand.backgroundDark : Brand.background,
  );
  final text = _textTheme(base.textTheme, scheme.onSurface, brandFonts);

  return base.copyWith(
    textTheme: text,
    extensions: [dark ? BrandColors.dark : BrandColors.light],
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      foregroundColor: scheme.onSurface,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: text.titleLarge,
    ),
    cardTheme: CardThemeData(
      color: scheme.surface,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: Radii.all(Radii.lg)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(48, 52),
        shape: const StadiumBorder(),
        textStyle: text.labelLarge,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(48, 52),
        shape: const StadiumBorder(),
        side: BorderSide(color: scheme.outlineVariant),
        textStyle: text.labelLarge,
      ),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: dark ? const Color(0xFF3CC3CF) : Brand.tealDeep,
      foregroundColor: dark ? Brand.ink : Colors.white,
      elevation: 6,
      highlightElevation: 10,
      shape: const StadiumBorder(),
      extendedTextStyle: text.labelLarge?.copyWith(fontSize: 16),
    ),
    chipTheme: ChipThemeData(
      shape: const StadiumBorder(),
      side: BorderSide(color: scheme.outlineVariant),
      selectedColor: Brand.yellow,
      labelStyle: text.labelLarge,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: scheme.surface,
      indicatorColor: dark ? const Color(0xFF1F3B40) : Brand.tealSoft,
      elevation: 0,
      height: 68,
      labelTextStyle: WidgetStatePropertyAll(text.labelSmall),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: scheme.surface,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(Radii.xl)),
      ),
    ),
    sliderTheme: const SliderThemeData(
      showValueIndicator: ShowValueIndicator.onDrag,
    ),
    dividerTheme: DividerThemeData(color: scheme.outlineVariant, space: 1),
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
        TargetPlatform.iOS: FadeForwardsPageTransitionsBuilder(),
      },
    ),
  );
}

TextTheme _textTheme(TextTheme base, Color ink, bool brandFonts) {
  final t = base
      .copyWith(
        displaySmall: base.displaySmall?.copyWith(
          fontWeight: FontWeight.w800,
          letterSpacing: -1,
        ),
        headlineMedium: base.headlineMedium?.copyWith(
          fontWeight: FontWeight.w800,
          letterSpacing: -0.5,
        ),
        headlineSmall: base.headlineSmall?.copyWith(
          fontWeight: FontWeight.w800,
          letterSpacing: -0.3,
        ),
        titleLarge: base.titleLarge?.copyWith(fontWeight: FontWeight.w700),
        titleMedium: base.titleMedium?.copyWith(fontWeight: FontWeight.w700),
        titleSmall: base.titleSmall?.copyWith(fontWeight: FontWeight.w700),
        labelLarge: base.labelLarge?.copyWith(fontWeight: FontWeight.w700),
      )
      .apply(bodyColor: ink, displayColor: ink);
  return brandFonts ? GoogleFonts.manropeTextTheme(t) : t;
}
