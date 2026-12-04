import 'package:material_ui/material_ui.dart';

/// Design tokens: the only place raw colors, radii, spacing and motion live.
/// Screens and components read these (or the ThemeData built from them).
abstract final class Brand {
  static const teal = Color(0xFF0E9AA7);
  static const tealDark = Color(0xFF0A7882);
  static const tealSoft = Color(0xFFE3F5F6);
  static const yellow = Color(0xFFFFC83D);
  static const yellowSoft = Color(0xFFFFF4D6);
  static const ink = Color(0xFF13212B);
  static const inkSoft = Color(0xFF5B6B76);
  static const inkFaint = Color(0xFF9AA6AE);
  static const background = Color(0xFFF3F6F7);
  static const surface = Color(0xFFFFFFFF);
  static const line = Color(0xFFE4EAED);
  static const success = Color(0xFF1F9D6B);
  static const warning = Color(0xFFF59E0B);
  static const danger = Color(0xFFE5484D);

  // Dark scheme.
  static const backgroundDark = Color(0xFF0D1417);
  static const surfaceDark = Color(0xFF162126);
  static const lineDark = Color(0xFF243138);
  static const inkDark = Color(0xFFECF2F4);
  static const inkSoftDark = Color(0xFF9DB0B8);

  /// Accelerator colors, same in charts, chips and tables: CPU, GPU, NPU.
  static const cpu = Color(0xFF3E7BFA);
  static const gpu = Color(0xFFFF8A3D);
  static const npu = Color(0xFF8B5CF6);
}

abstract final class Space {
  static const xxs = 4.0;
  static const xs = 8.0;
  static const sm = 12.0;
  static const md = 16.0;
  static const lg = 20.0;
  static const xl = 24.0;
  static const xxl = 32.0;
}

abstract final class Radii {
  static const sm = 12.0;
  static const md = 16.0;
  static const lg = 22.0;
  static const xl = 28.0;

  /// Bottom corners of the teal header.
  static const header = 36.0;
  static const pill = 999.0;

  static BorderRadius all(double r) => BorderRadius.circular(r);
}

abstract final class Shadows {
  static const soft = [
    BoxShadow(color: Color(0x1413212B), blurRadius: 24, offset: Offset(0, 8)),
  ];
  static const lifted = [
    BoxShadow(color: Color(0x2213212B), blurRadius: 32, offset: Offset(0, 14)),
  ];
  static const none = <BoxShadow>[];
}

abstract final class Motion {
  static const fast = Duration(milliseconds: 180);
  static const normal = Duration(milliseconds: 280);
  static const slow = Duration(milliseconds: 480);
  static const counter = Duration(milliseconds: 650);
  static const curve = Curves.easeOutCubic;
  static const emphasized = Curves.easeOutBack;
}
