import 'package:material_ui/material_ui.dart';

import '../core/design/app_theme.dart';
import '../core/design/tokens.dart';

/// Kept for existing call sites; the design system lives in lib/core/design.
ThemeData buildTheme(Brightness brightness, {bool brandFonts = false}) =>
    buildAppTheme(brightness, brandFonts: brandFonts);

/// Fixed colors per accelerator (index = AcceleratorKind.index): CPU, GPU, NPU.
Color acceleratorColor(int index, Brightness b) =>
    const [Brand.cpu, Brand.gpu, Brand.npu][index % 3];
