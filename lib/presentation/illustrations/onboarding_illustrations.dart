import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/design/labels.dart';
import '../../core/design/tokens.dart';

/// The three onboarding scenes. All vector, drawn in code (no assets).
enum OnboardingArt { count, offline, restock }

/// Onboarding illustration that plays a short entrance once when built.
class OnboardingIllustration extends StatelessWidget {
  const OnboardingIllustration({super.key, required this.art});

  final OnboardingArt art;

  @override
  Widget build(BuildContext context) {
    final palette = _Palette(Theme.of(context).brightness == Brightness.dark);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 1100),
      builder: (context, t, _) => CustomPaint(
        size: Size.infinite,
        painter: switch (art) {
          OnboardingArt.count => _CountShelfArt(t, palette),
          OnboardingArt.offline => _OfflineArt(t, palette),
          OnboardingArt.restock => _RestockArt(t, palette),
        },
      ),
    );
  }
}

/// Colors for the scenes, light or dark; everything else comes from [Brand].
class _Palette {
  _Palette(this.dark);

  final bool dark;

  Color get blob => dark ? const Color(0xFF123238) : Brand.tealSoft;
  Color get card => dark ? Brand.surfaceDark : Brand.surface;
  Color get phone => dark ? const Color(0xFF2B3C44) : Brand.ink;
  Color get screen => dark ? const Color(0xFF0F1A1E) : Brand.surface;
  Color get board => dark ? const Color(0xFF3A4A52) : const Color(0xFFB9DADD);
  Color get line => dark ? Brand.lineDark : Brand.line;
  Color get inkSoft => dark ? Brand.inkSoftDark : Brand.inkSoft;
  Color get teal => dark ? const Color(0xFF3CC3CF) : Brand.teal;
  Color get shadow => dark ? const Color(0x66000000) : const Color(0x2213212B);
}

/// Shared scaffolding: a 300x300 design space centered in the canvas, the
/// soft background blob and helpers.
abstract class _Art extends CustomPainter {
  _Art(this.t, this.p);

  /// Entrance progress 0..1.
  final double t;
  final _Palette p;

  void draw(Canvas canvas);

  @override
  void paint(Canvas canvas, Size size) {
    final s = math.min(size.width, size.height) / 300;
    canvas.save();
    canvas.translate((size.width - 300 * s) / 2, (size.height - 300 * s) / 2);
    canvas.scale(s);
    final grow = Curves.easeOutCubic.transform(_phase(0, 0.5));
    canvas.drawCircle(
      const Offset(150, 152),
      128 * (0.85 + 0.15 * grow),
      Paint()..color = p.blob,
    );
    draw(canvas);
    canvas.restore();
  }

  /// Local progress of a phase that runs from [from] to [to] of [t].
  double _phase(double from, double to) =>
      ((t - from) / (to - from)).clamp(0.0, 1.0);

  double _pop(double from, double to) =>
      Curves.easeOutBack.transform(_phase(from, to));

  void _shadowed(Canvas canvas, RRect r, Color fill) {
    canvas.drawRRect(
      r.shift(const Offset(0, 8)),
      Paint()
        ..color = p.shadow
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12),
    );
    canvas.drawRRect(r, Paint()..color = fill);
  }

  /// Draws a phone body and returns the screen rect.
  Rect _phone(Canvas canvas, Rect body) {
    final r = RRect.fromRectAndRadius(body, const Radius.circular(24));
    _shadowed(canvas, r, p.phone);
    final screen = body.deflate(7);
    canvas.drawRRect(
      RRect.fromRectAndRadius(screen, const Radius.circular(18)),
      Paint()..color = p.screen,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(body.center.dx, screen.top + 9),
          width: 30,
          height: 7,
        ),
        const Radius.circular(4),
      ),
      Paint()..color = p.phone,
    );
    return screen;
  }

  void _text(
    Canvas canvas,
    String text,
    Offset center,
    double size,
    Color color, {
    FontWeight weight = FontWeight.w800,
  }) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(fontSize: size, color: color, fontWeight: weight),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, center - Offset(tp.width / 2, tp.height / 2));
  }

  void _scaled(Canvas canvas, Offset at, double scale, void Function() body) {
    if (scale <= 0) return;
    canvas.save();
    canvas.translate(at.dx, at.dy);
    canvas.scale(scale);
    canvas.translate(-at.dx, -at.dy);
    body();
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _Art old) => old.t != t || old.p.dark != p.dark;
}

/// Page 1: a phone framing a shelf, rounded detection boxes and a counter.
class _CountShelfArt extends _Art {
  _CountShelfArt(super.t, super.p);

  static const _labels = [
    'bottle',
    'cup',
    'banana',
    'apple',
    'orange',
    'bottle',
  ];

  @override
  void draw(Canvas canvas) {
    // Decorations.
    canvas.drawCircle(
      Offset(54, 78),
      9 * _pop(0.2, 0.5),
      Paint()..color = Brand.yellow,
    );
    canvas.drawCircle(
      const Offset(252, 236),
      7,
      Paint()
        ..color = p.teal.withValues(alpha: _phase(0.3, 0.6))
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );

    // The shelf the phone is pointed at, continuing past the phone edges.
    const rows = [118.0, 176.0, 234.0];
    for (final y in rows) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(30, y, 240, 6),
          const Radius.circular(3),
        ),
        Paint()..color = p.board,
      );
    }
    final rng = math.Random(7);
    final products = <Rect>[];
    final colors = <Color>[];
    for (var r = 0; r < rows.length; r++) {
      for (var i = 0; i < 9; i++) {
        final w = 15.0 + rng.nextInt(4);
        final h = 26.0 + rng.nextInt(14);
        final x = 36 + i * 26.0;
        products.add(Rect.fromLTWH(x, rows[r] - h, w, h));
        colors.add(labelColor(_labels[(i + r * 2) % _labels.length]));
      }
    }
    for (var i = 0; i < products.length; i++) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(products[i], const Radius.circular(6)),
        Paint()..color = colors[i].withValues(alpha: 0.35),
      );
    }

    // Phone slides up into place.
    final lift = 24 * (1 - Curves.easeOutCubic.transform(_phase(0, 0.45)));
    canvas.save();
    canvas.translate(0, lift);
    final body = Rect.fromLTWH(94, 40, 112, 232);
    final r = RRect.fromRectAndRadius(body, const Radius.circular(24));
    _shadowed(canvas, r, p.phone);
    final screen = body.deflate(7);
    canvas.save();
    canvas.clipRRect(
      RRect.fromRectAndRadius(screen, const Radius.circular(18)),
    );
    canvas.drawRect(screen, Paint()..color = p.screen);
    canvas.translate(0, -lift); // the shelf seen through the screen stays put
    for (final y in rows) {
      canvas.drawRect(Rect.fromLTWH(30, y, 240, 6), Paint()..color = p.board);
    }
    final inside = <int>[];
    for (var i = 0; i < products.length; i++) {
      final pr = products[i];
      canvas.drawRRect(
        RRect.fromRectAndRadius(pr, const Radius.circular(6)),
        Paint()..color = colors[i],
      );
      if (pr.left >= screen.left + 2 && pr.right <= screen.right - 2) {
        inside.add(i);
      }
    }
    // Detection boxes appear one by one.
    for (var k = 0; k < inside.length; k++) {
      final a = _phase(0.35 + k * 0.035, 0.5 + k * 0.035);
      if (a == 0) continue;
      final box = products[inside[k]].inflate(3.5);
      canvas.drawRRect(
        RRect.fromRectAndRadius(box, const Radius.circular(8)),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2
          ..color = (k.isEven ? Brand.yellow : p.teal).withValues(alpha: a),
      );
    }
    canvas.restore();
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(body.center.dx, screen.top + 9),
          width: 30,
          height: 7,
        ),
        const Radius.circular(4),
      ),
      Paint()..color = p.phone,
    );
    // Viewfinder corners.
    final corner = Paint()
      ..color = Colors.white.withValues(alpha: 0.9 * _phase(0.3, 0.5))
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    final f = screen.deflate(10);
    for (final (c, dx, dy) in [
      (f.topLeft, 1.0, 1.0),
      (f.topRight, -1.0, 1.0),
      (f.bottomLeft, 1.0, -1.0),
      (f.bottomRight, -1.0, -1.0),
    ]) {
      canvas.drawLine(c, c + Offset(14 * dx, 0), corner);
      canvas.drawLine(c, c + Offset(0, 14 * dy), corner);
    }
    canvas.restore();

    // Counter bubble pops in.
    final count = (inside.length * Curves.easeOut.transform(_phase(0.45, 0.85)))
        .round();
    _scaled(canvas, const Offset(210, 64), _pop(0.6, 0.95), () {
      final bubble = RRect.fromRectAndRadius(
        Rect.fromLTWH(170, 44, 92, 42),
        const Radius.circular(21),
      );
      _shadowed(canvas, bubble, Brand.yellow);
      final tail = Path()
        ..moveTo(182, 80)
        ..lineTo(172, 96)
        ..lineTo(196, 84)
        ..close();
      canvas.drawPath(tail, Paint()..color = Brand.yellow);
      canvas.drawCircle(const Offset(191, 65), 11, Paint()..color = Brand.ink);
      final check = Path()
        ..moveTo(186, 65)
        ..lineTo(190, 69)
        ..lineTo(197, 61);
      canvas.drawPath(
        check,
        Paint()
          ..color = Brand.yellow
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.4
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
      _text(canvas, '$count', const Offset(226, 65), 20, Brand.ink);
    });
  }
}

/// Page 2: phone with a shield, no Wi-Fi, no cloud, airplane mode.
class _OfflineArt extends _Art {
  _OfflineArt(super.t, super.p);

  @override
  void draw(Canvas canvas) {
    // Dashed orbit.
    final orbit = Paint()
      ..color = p.teal.withValues(alpha: 0.35 * _phase(0.1, 0.5))
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    for (var a = 0.0; a < math.pi * 2; a += math.pi / 18) {
      canvas.drawArc(
        Rect.fromCircle(center: const Offset(150, 152), radius: 112),
        a,
        math.pi / 36,
        false,
        orbit,
      );
    }

    final lift = 20 * (1 - Curves.easeOutCubic.transform(_phase(0, 0.45)));
    canvas.save();
    canvas.translate(0, lift);
    final screen = _phone(canvas, Rect.fromLTWH(104, 52, 92, 196));
    // Shield with a check.
    _scaled(canvas, const Offset(150, 128), _pop(0.25, 0.6), () {
      final shield = Path()
        ..moveTo(150, 96)
        ..lineTo(178, 106)
        ..quadraticBezierTo(180, 148, 150, 166)
        ..quadraticBezierTo(120, 148, 122, 106)
        ..close();
      canvas.drawPath(shield, Paint()..color = p.teal);
      canvas.drawPath(
        Path()
          ..moveTo(138, 130)
          ..lineTo(147, 139)
          ..lineTo(163, 120),
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
    });
    // Placeholder lines: "on-device" status text.
    final bar = Paint()..color = p.line;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(screen.center.dx, 188),
          width: 56,
          height: 8,
        ),
        const Radius.circular(4),
      ),
      bar,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(screen.center.dx, 204),
          width: 38,
          height: 8,
        ),
        const Radius.circular(4),
      ),
      bar,
    );
    canvas.restore();

    // Badges around the phone.
    _badge(
      canvas,
      const Offset(64, 112),
      _pop(0.4, 0.7),
      p.card,
      () => _wifiOff(canvas, const Offset(64, 116)),
    );
    _badge(
      canvas,
      const Offset(240, 192),
      _pop(0.5, 0.8),
      p.card,
      () => _cloudOff(canvas, const Offset(240, 194)),
    );
    _badge(
      canvas,
      const Offset(232, 84),
      _pop(0.6, 0.9),
      Brand.yellow,
      () => _plane(canvas, const Offset(232, 84)),
      radius: 22,
    );
    canvas.drawCircle(
      const Offset(70, 214),
      6 * _pop(0.7, 1),
      Paint()..color = Brand.yellow,
    );
  }

  void _badge(
    Canvas canvas,
    Offset c,
    double scale,
    Color fill,
    void Function() icon, {
    double radius = 28,
  }) {
    _scaled(canvas, c, scale, () {
      canvas.drawCircle(
        c + const Offset(0, 6),
        radius,
        Paint()
          ..color = p.shadow
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
      );
      canvas.drawCircle(c, radius, Paint()..color = fill);
      icon();
    });
  }

  Paint get _slash => Paint()
    ..color = Brand.danger
    ..strokeWidth = 3.4
    ..strokeCap = StrokeCap.round;

  void _wifiOff(Canvas canvas, Offset c) {
    final arc = Paint()
      ..color = p.inkSoft
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.2
      ..strokeCap = StrokeCap.round;
    for (final r in [6.0, 12.0, 18.0]) {
      canvas.drawArc(
        Rect.fromCircle(center: c, radius: r),
        -math.pi * 0.78,
        math.pi * 0.56,
        false,
        arc,
      );
    }
    canvas.drawCircle(c, 2.6, Paint()..color = p.inkSoft);
    canvas.drawLine(
      c + const Offset(-14, -20),
      c + const Offset(14, 6),
      _slash,
    );
  }

  void _cloudOff(Canvas canvas, Offset c) {
    final fill = Paint()..color = p.inkSoft;
    canvas.drawCircle(c + const Offset(-7, 2), 7, fill);
    canvas.drawCircle(c + const Offset(2, -3), 9, fill);
    canvas.drawCircle(c + const Offset(10, 3), 6, fill);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTRB(c.dx - 14, c.dy + 1, c.dx + 16, c.dy + 9),
        const Radius.circular(4),
      ),
      fill,
    );
    canvas.drawLine(
      c + const Offset(-14, -14),
      c + const Offset(14, 14),
      _slash,
    );
  }

  void _plane(Canvas canvas, Offset c) {
    const pts = [
      (0.0, -13.0),
      (2.2, -9.0),
      (2.2, -3.0),
      (12.0, 3.0),
      (12.0, 6.0),
      (2.2, 3.0),
      (2.2, 9.0),
      (5.0, 12.0),
      (5.0, 14.0),
      (0.0, 12.5),
      (-5.0, 14.0),
      (-5.0, 12.0),
      (-2.2, 9.0),
      (-2.2, 3.0),
      (-12.0, 6.0),
      (-12.0, 3.0),
      (-2.2, -3.0),
      (-2.2, -9.0),
    ];
    final path = Path()..moveTo(pts.first.$1, pts.first.$2);
    for (final (x, y) in pts.skip(1)) {
      path.lineTo(x, y);
    }
    path.close();
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.rotate(math.pi / 4);
    canvas.drawPath(path, Paint()..color = Brand.ink);
    canvas.restore();
  }
}

/// Page 3: a restock checklist and CPU / GPU / NPU chips.
class _RestockArt extends _Art {
  _RestockArt(super.t, super.p);

  @override
  void draw(Canvas canvas) {
    final lift = 20 * (1 - Curves.easeOutCubic.transform(_phase(0, 0.45)));
    canvas.save();
    canvas.translate(0, lift);
    final board = RRect.fromRectAndRadius(
      const Rect.fromLTWH(46, 58, 150, 196),
      const Radius.circular(20),
    );
    _shadowed(canvas, board, p.card);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(96, 48, 50, 20),
        const Radius.circular(8),
      ),
      Paint()..color = Brand.yellow,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(64, 86, 78, 10),
        const Radius.circular(5),
      ),
      Paint()..color = p.inkSoft.withValues(alpha: 0.7),
    );
    const rows = [
      ('bottle', 0.0),
      ('cup', 1.0),
      ('banana', 2.0),
      ('apple', 3.0),
    ];
    for (final (label, i) in rows) {
      final y = 122 + i * 32;
      final a = _phase(0.25 + i * 0.1, 0.45 + i * 0.1);
      if (a == 0) continue;
      canvas.save();
      canvas.translate(-10 * (1 - a), 0);
      canvas.drawCircle(
        Offset(70, y),
        7,
        Paint()..color = labelColor(label).withValues(alpha: a),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(84, y - 4, 52 - i * 6, 8),
          const Radius.circular(4),
        ),
        Paint()..color = p.line.withValues(alpha: a),
      );
      if (i < 3) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(146, y - 8, 34, 16),
            const Radius.circular(8),
          ),
          Paint()
            ..color = (i == 0 ? Brand.danger : Brand.warning).withValues(
              alpha: 0.22 * a,
            ),
        );
        _text(
          canvas,
          '+${12 - (i * 4).round()}',
          Offset(163, y),
          9,
          (i == 0 ? Brand.danger : Brand.warning).withValues(alpha: a),
        );
      } else {
        canvas.drawCircle(
          Offset(163, y),
          8,
          Paint()..color = Brand.success.withValues(alpha: a),
        );
        canvas.drawPath(
          Path()
            ..moveTo(159, y)
            ..lineTo(162, y + 3)
            ..lineTo(167, y - 3),
          Paint()
            ..color = Colors.white.withValues(alpha: a)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2
            ..strokeCap = StrokeCap.round,
        );
      }
      canvas.restore();
    }
    canvas.restore();

    // Accelerator chips, staggered.
    _chip(
      canvas,
      const Offset(222, 96),
      'CPU',
      Brand.cpu,
      _pop(0.45, 0.75),
      40,
    );
    _chip(
      canvas,
      const Offset(248, 160),
      'GPU',
      Brand.gpu,
      _pop(0.55, 0.85),
      40,
    );
    _chip(
      canvas,
      const Offset(218, 222),
      'NPU',
      Brand.npu,
      _pop(0.65, 0.95),
      46,
    );

    // Speed streaks next to the NPU.
    final streak = Paint()
      ..color = Brand.npu.withValues(alpha: 0.5 * _phase(0.8, 1))
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(const Offset(252, 212), const Offset(272, 212), streak);
    canvas.drawLine(const Offset(256, 224), const Offset(282, 224), streak);
    canvas.drawLine(const Offset(252, 236), const Offset(270, 236), streak);
  }

  void _chip(
    Canvas canvas,
    Offset c,
    String label,
    Color color,
    double scale,
    double size,
  ) {
    _scaled(canvas, c, scale, () {
      final pin = Paint()
        ..color = color.withValues(alpha: 0.55)
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round;
      final h = size / 2;
      for (var k = -1; k <= 1; k++) {
        final o = k * size * 0.24;
        canvas.drawLine(c + Offset(o, -h), c + Offset(o, -h - 6), pin);
        canvas.drawLine(c + Offset(o, h), c + Offset(o, h + 6), pin);
        canvas.drawLine(c + Offset(-h, o), c + Offset(-h - 6, o), pin);
        canvas.drawLine(c + Offset(h, o), c + Offset(h + 6, o), pin);
      }
      final body = RRect.fromRectAndRadius(
        Rect.fromCenter(center: c, width: size, height: size),
        Radius.circular(size * 0.24),
      );
      _shadowed(canvas, body, color);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: c, width: size * 0.66, height: size * 0.66),
          Radius.circular(size * 0.16),
        ),
        Paint()..color = Colors.white.withValues(alpha: 0.22),
      );
      _text(canvas, label, c, size * 0.26, Colors.white);
    });
  }
}
