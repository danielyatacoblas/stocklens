import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../domain/device.dart';
import '../../domain/entities/frame.dart';
import 'demo_detector.dart';

/// Fixed synthetic shelf image, repeated at [fps]. Used when there is no
/// camera, for the benchmark "fixed input" mode and in tests.
class StillFrameSource implements FrameSource {
  StillFrameSource({this.fps = 30, this.width = 480, this.height = 640})
    : frame = syntheticShelfFrame(width, height);

  final int fps;
  final int width;
  final int height;
  final FrameData frame;
  Timer? _timer;

  @override
  String get name => 'Still test frames';

  @override
  bool get isLive => false;

  @override
  Future<void> start(void Function(FrameData frame) onFrame) async {
    _timer?.cancel();
    _timer = Timer.periodic(
      Duration(microseconds: 1000000 ~/ fps),
      (_) => onFrame(frame),
    );
  }

  @override
  Future<void> stop() async {
    _timer?.cancel();
    _timer = null;
  }

  @override
  Widget buildPreview(BuildContext context) => AspectRatio(
    aspectRatio: width / height,
    child: const CustomPaint(painter: ShelfPainter(), size: Size.infinite),
  );

  @override
  Future<void> dispose() => stop();
}

/// RGB frame with the same layout [ShelfPainter] draws.
FrameData syntheticShelfFrame(int width, int height) {
  int inBox(double x, double y) {
    for (final d in demoShelf) {
      final b = d.box;
      if (x >= b.left && x <= b.right && y >= b.top && y <= b.bottom) {
        return d.classId;
      }
    }
    return -1;
  }

  return FrameData.rgb(width, height, (x, y) {
    final nx = x / width;
    final ny = y / height;
    if ((ny > 0.42 && ny < 0.46) || (ny > 0.80 && ny < 0.84)) {
      return (120, 84, 50);
    }
    return switch (inBox(nx, ny)) {
      0 => (40, 140, 90),
      1 => (230, 230, 225),
      2 => (200, 120, 60),
      _ => (236, 232, 222),
    };
  });
}

/// Illustrated sample shelf: a wall, a metal-framed unit with two wooden
/// boards, and bottles, cups and a bowl drawn exactly inside the [demoShelf]
/// boxes (same layout as [syntheticShelfFrame]). This is what the camera
/// screen shows in demo mode and in the portfolio screenshots.
class ShelfPainter extends CustomPainter {
  const ShelfPainter();

  static const _bottleColors = [
    Color(0xFF1F9D6B),
    Color(0xFFE5484D),
    Color(0xFF0E9AA7),
    Color(0xFFFF8A3D),
    Color(0xFF3E7BFA),
  ];
  static const _cupBands = [
    Color(0xFF3E7BFA),
    Color(0xFF0E9AA7),
    Color(0xFF8B5CF6),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    Rect r(double l, double t, double rr, double b) =>
        Rect.fromLTRB(l * w, t * h, rr * w, b * h);

    // Wall.
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = ui.Gradient.linear(Offset.zero, Offset(0, h), const [
          Color(0xFFF6F1E8),
          Color(0xFFE9E1D3),
        ]),
    );
    // Back panel of the unit.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        r(0.02, 0.03, 0.98, 0.86),
        Radius.circular(w * 0.02),
      ),
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(0, 0.03 * h),
          Offset(0, 0.86 * h),
          const [Color(0xFFEFE8DC), Color(0xFFE2D8C7)],
        ),
    );
    // Floor.
    canvas.drawRect(
      r(0, 0.86, 1, 1),
      Paint()
        ..shader = ui.Gradient.linear(Offset(0, 0.86 * h), Offset(0, h), const [
          Color(0xFFD9CFBF),
          Color(0xFFCBBFAC),
        ]),
    );
    // Metal side posts.
    for (final x in [0.005, 0.965]) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          r(x, 0.02, x + 0.03, 0.9),
          Radius.circular(w * 0.01),
        ),
        Paint()
          ..shader = ui.Gradient.linear(
            Offset(x * w, 0),
            Offset((x + 0.03) * w, 0),
            const [Color(0xFFC9D2D8), Color(0xFF8E9AA2)],
          ),
      );
    }

    // Product shadows first, so boards and products sit on top.
    for (final d in demoShelf) {
      final b = r(d.box.left, d.box.top, d.box.right, d.box.bottom);
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(b.center.dx + b.width * 0.06, b.bottom),
          width: b.width * 0.95,
          height: h * 0.018,
        ),
        Paint()
          ..color = const Color(0x33000000)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
      );
    }

    var bottle = 0;
    var cup = 0;
    for (final d in demoShelf) {
      final b = r(d.box.left, d.box.top, d.box.right, d.box.bottom);
      switch (d.classId) {
        case 0:
          _bottle(canvas, b, _bottleColors[bottle++ % _bottleColors.length]);
        case 1:
          _cup(canvas, b, _cupBands[cup++ % _cupBands.length]);
        default:
          _bowl(canvas, b, const Color(0xFFFF8A3D));
      }
    }

    // Wooden boards (front edge) with a soft shadow below.
    for (final y in [0.42, 0.80]) {
      final board = r(0.02, y, 0.98, y + 0.04);
      canvas.drawRect(
        r(0.02, y + 0.04, 0.98, y + 0.065),
        Paint()
          ..shader = ui.Gradient.linear(
            Offset(0, (y + 0.04) * h),
            Offset(0, (y + 0.065) * h),
            const [Color(0x40000000), Color(0x00000000)],
          ),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(board, Radius.circular(h * 0.006)),
        Paint()
          ..shader = ui.Gradient.linear(board.topLeft, board.bottomLeft, const [
            Color(0xFFB07A48),
            Color(0xFF7A5230),
          ]),
      );
      canvas.drawLine(
        board.topLeft + Offset(w * 0.005, 1),
        board.topRight + Offset(-w * 0.005, 1),
        Paint()
          ..color = const Color(0xFFD9A774)
          ..strokeWidth = 1.5,
      );
    }

    // Price tags on the board edge, one per product.
    for (final d in demoShelf) {
      final board = d.box.bottom < 0.6 ? 0.42 : 0.80;
      final cx = (d.box.left + d.box.right) / 2 * w;
      final tag = Rect.fromCenter(
        center: Offset(cx, (board + 0.02) * h),
        width: w * 0.075,
        height: h * 0.024,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(tag, Radius.circular(h * 0.004)),
        Paint()..color = const Color(0xFFFFC83D),
      );
      canvas.drawLine(
        Offset(tag.left + tag.width * 0.2, tag.center.dy),
        Offset(tag.right - tag.width * 0.2, tag.center.dy),
        Paint()
          ..color = const Color(0xFF13212B)
          ..strokeWidth = math.max(1, h * 0.004)
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  void _bottle(Canvas canvas, Rect b, Color color) {
    final bw = b.width * 0.82;
    final cx = b.center.dx;
    final neckW = bw * 0.36;
    final capH = b.height * 0.07;
    final neckBottom = b.top + b.height * 0.26;
    final shoulder = b.top + b.height * 0.4;
    final body = Path()
      ..moveTo(cx - neckW / 2, b.top + capH)
      ..lineTo(cx - neckW / 2, neckBottom)
      ..quadraticBezierTo(
        cx - bw / 2,
        neckBottom + (shoulder - neckBottom) * 0.3,
        cx - bw / 2,
        shoulder,
      )
      ..lineTo(cx - bw / 2, b.bottom - bw * 0.12)
      ..quadraticBezierTo(
        cx - bw / 2,
        b.bottom,
        cx - bw / 2 + bw * 0.12,
        b.bottom,
      )
      ..lineTo(cx + bw / 2 - bw * 0.12, b.bottom)
      ..quadraticBezierTo(
        cx + bw / 2,
        b.bottom,
        cx + bw / 2,
        b.bottom - bw * 0.12,
      )
      ..lineTo(cx + bw / 2, shoulder)
      ..quadraticBezierTo(
        cx + bw / 2,
        neckBottom + (shoulder - neckBottom) * 0.3,
        cx + neckW / 2,
        neckBottom,
      )
      ..lineTo(cx + neckW / 2, b.top + capH)
      ..close();
    canvas.drawPath(
      body,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(cx - bw / 2, 0),
          Offset(cx + bw / 2, 0),
          [
            Color.lerp(color, const Color(0xFFFFFFFF), 0.18)!,
            color,
            Color.lerp(color, const Color(0xFF000000), 0.25)!,
          ],
          const [0, 0.55, 1],
        ),
    );
    // Cap.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(cx - neckW * 0.62, b.top, neckW * 1.24, capH * 1.1),
        Radius.circular(capH * 0.35),
      ),
      Paint()..color = Color.lerp(color, const Color(0xFF13212B), 0.55)!,
    );
    // Label.
    final label = Rect.fromLTRB(
      cx - bw / 2,
      b.top + b.height * 0.55,
      cx + bw / 2,
      b.top + b.height * 0.78,
    );
    canvas.drawRect(label, Paint()..color = const Color(0xFFFAF7F0));
    canvas.drawRect(
      Rect.fromLTRB(
        label.left,
        label.top + label.height * 0.38,
        label.right,
        label.top + label.height * 0.62,
      ),
      Paint()..color = color.withValues(alpha: 0.85),
    );
    // Glass highlight.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(
          cx - bw * 0.34,
          shoulder + b.height * 0.02,
          bw * 0.1,
          b.height * 0.42,
        ),
        Radius.circular(bw * 0.05),
      ),
      Paint()..color = const Color(0x55FFFFFF),
    );
  }

  void _cup(Canvas canvas, Rect b, Color band) {
    final cx = b.center.dx - b.width * 0.06;
    final topW = b.width * 0.72;
    final botW = b.width * 0.54;
    final top = b.top + b.height * 0.12;
    final rimH = b.height * 0.16;
    // Handle.
    canvas.drawArc(
      Rect.fromLTWH(
        cx + topW * 0.32,
        top + b.height * 0.16,
        b.width * 0.32,
        b.height * 0.44,
      ),
      -math.pi / 2,
      math.pi,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = b.width * 0.07
        ..color = const Color(0xFFE6E2D8),
    );
    final body = Path()
      ..moveTo(cx - topW / 2, top)
      ..lineTo(cx + topW / 2, top)
      ..lineTo(cx + botW / 2, b.bottom - b.height * 0.04)
      ..quadraticBezierTo(
        cx + botW / 2,
        b.bottom,
        cx + botW / 2 - b.width * 0.04,
        b.bottom,
      )
      ..lineTo(cx - botW / 2 + b.width * 0.04, b.bottom)
      ..quadraticBezierTo(
        cx - botW / 2,
        b.bottom,
        cx - botW / 2,
        b.bottom - b.height * 0.04,
      )
      ..close();
    canvas.drawPath(
      body,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(cx - topW / 2, 0),
          Offset(cx + topW / 2, 0),
          const [Color(0xFFFFFFFF), Color(0xFFF1EEE7), Color(0xFFD9D4C9)],
          const [0, 0.5, 1],
        ),
    );
    // Sleeve band.
    final bandTop = top + (b.bottom - top) * 0.38;
    final bandBottom = top + (b.bottom - top) * 0.7;
    double halfAt(double y) =>
        topW / 2 + (botW / 2 - topW / 2) * ((y - top) / (b.bottom - top));
    canvas.drawPath(
      Path()
        ..moveTo(cx - halfAt(bandTop), bandTop)
        ..lineTo(cx + halfAt(bandTop), bandTop)
        ..lineTo(cx + halfAt(bandBottom), bandBottom)
        ..lineTo(cx - halfAt(bandBottom), bandBottom)
        ..close(),
      Paint()..color = band,
    );
    // Rim with coffee inside.
    final rim = Rect.fromCenter(
      center: Offset(cx, top),
      width: topW,
      height: rimH,
    );
    canvas.drawOval(rim, Paint()..color = const Color(0xFFF7F4EE));
    canvas.drawOval(
      rim.deflate(rimH * 0.18),
      Paint()..color = const Color(0xFF6B4226),
    );
  }

  void _bowl(Canvas canvas, Rect b, Color color) {
    final cx = b.center.dx;
    final rimY = b.top + b.height * 0.22;
    final bw = b.width * 0.94;
    final rimH = b.height * 0.26;
    final footW = bw * 0.36;
    final footTop = b.bottom - b.height * 0.1;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTRB(cx - footW / 2, footTop, cx + footW / 2, b.bottom),
        Radius.circular(b.height * 0.03),
      ),
      Paint()..color = Color.lerp(color, const Color(0xFF000000), 0.3)!,
    );
    final body = Path()
      ..moveTo(cx - bw / 2, rimY)
      ..cubicTo(cx - bw / 2, footTop, cx - footW, footTop + 1, cx, footTop + 1)
      ..cubicTo(
        cx + footW,
        footTop + 1,
        cx + bw / 2,
        footTop,
        cx + bw / 2,
        rimY,
      )
      ..close();
    canvas.drawPath(
      body,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(cx - bw / 2, 0),
          Offset(cx + bw / 2, 0),
          [
            Color.lerp(color, const Color(0xFFFFFFFF), 0.25)!,
            color,
            Color.lerp(color, const Color(0xFF000000), 0.25)!,
          ],
          const [0, 0.5, 1],
        ),
    );
    final rim = Rect.fromCenter(
      center: Offset(cx, rimY),
      width: bw,
      height: rimH,
    );
    canvas.drawOval(
      rim,
      Paint()..color = Color.lerp(color, const Color(0xFFFFFFFF), 0.35)!,
    );
    canvas.drawOval(
      rim.deflate(rimH * 0.15),
      Paint()..color = Color.lerp(color, const Color(0xFF000000), 0.35)!,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
