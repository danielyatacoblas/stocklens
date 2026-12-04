import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../application/benchmark_controller.dart';
import '../../core/design/design.dart';
import '../../domain/accelerator.dart';

/// Multi-series line chart: one smooth line per accelerator with a soft
/// gradient fill, x in seconds, minimal axes.
class LineChart extends StatelessWidget {
  const LineChart({
    super.key,
    required this.series,
    required this.unit,
    this.isIOS = false,
    this.height = 132,
    this.emptyText = 'No data yet',
  });

  final Map<AcceleratorKind, List<SeriesPoint>> series;
  final String unit;
  final bool isIOS;
  final double height;
  final String emptyText;

  static String _fmt(double v) =>
      v.abs() >= 100 ? v.toStringAsFixed(0) : v.toStringAsFixed(1);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = BrandColors.of(context);
    final small = theme.textTheme.labelSmall?.copyWith(color: c.inkSoft);
    final points = [for (final s in series.values) ...s];
    if (points.isEmpty) {
      return SizedBox(
        height: height,
        child: CustomPaint(
          painter: _GridPainter(c.line),
          child: Center(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.show_chart_rounded, size: 18, color: c.inkSoft),
                const SizedBox(width: 6),
                Text(emptyText, style: small),
              ],
            ),
          ),
        ),
      );
    }
    var minX = points.map((p) => p.t).reduce(math.min);
    var maxX = points.map((p) => p.t).reduce(math.max);
    var minY = points.map((p) => p.v).reduce(math.min);
    var maxY = points.map((p) => p.v).reduce(math.max);
    if (maxX <= minX) maxX = minX + 1;
    if (maxY <= minY) {
      minY -= 1;
      maxY += 1;
    }
    final kinds = series.keys.toList()
      ..sort((a, b) => a.index.compareTo(b.index));
    final colors = {
      for (final k in kinds) k: acceleratorColor(k.index, theme.brightness),
    };
    const axisWidth = 48.0;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: height,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                width: axisWidth,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${_fmt(maxY)} $unit', style: small),
                    Text('${_fmt(minY)} $unit', style: small),
                  ],
                ),
              ),
              Expanded(
                child: TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: 1),
                  duration: Motion.slow,
                  curve: Motion.curve,
                  builder: (context, reveal, _) => CustomPaint(
                    painter: _LinePainter(
                      series: {for (final k in kinds) k: series[k]!},
                      colors: colors,
                      grid: c.line,
                      minX: minX,
                      maxX: maxX,
                      minY: minY,
                      maxY: maxY,
                      reveal: reveal,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(left: axisWidth, top: Space.xxs),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('${_fmt(minX)} s', style: small),
              Text('${_fmt(maxX)} s', style: small),
            ],
          ),
        ),
        const SizedBox(height: Space.xs),
        Wrap(
          spacing: Space.md,
          runSpacing: Space.xxs,
          children: [
            for (final k in kinds)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: colors[k],
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    k.label(isIOS: isIOS),
                    style: theme.textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
          ],
        ),
      ],
    );
  }
}

class _GridPainter extends CustomPainter {
  _GridPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) => _dashedGrid(canvas, size, color);

  @override
  bool shouldRepaint(_GridPainter old) => old.color != color;
}

void _dashedGrid(Canvas canvas, Size size, Color color) {
  final p = Paint()
    ..color = color
    ..strokeWidth = 1;
  for (final f in [0.0, 0.5, 1.0]) {
    final y = (f * (size.height - 1)).roundToDouble() + 0.5;
    for (var x = 0.0; x < size.width; x += 8) {
      canvas.drawLine(Offset(x, y), Offset(math.min(x + 4, size.width), y), p);
    }
  }
}

class _LinePainter extends CustomPainter {
  _LinePainter({
    required this.series,
    required this.colors,
    required this.grid,
    required this.minX,
    required this.maxX,
    required this.minY,
    required this.maxY,
    required this.reveal,
  });

  final Map<AcceleratorKind, List<SeriesPoint>> series;
  final Map<AcceleratorKind, Color> colors;
  final Color grid;
  final double minX, maxX, minY, maxY;
  final double reveal;

  @override
  void paint(Canvas canvas, Size size) {
    _dashedGrid(canvas, size, grid);
    const inset = 6.0;
    final h = size.height - inset * 2;
    Offset map(SeriesPoint p) => Offset(
      (p.t - minX) / (maxX - minX) * size.width,
      inset + h - (p.v - minY) / (maxY - minY) * h,
    );
    canvas.save();
    canvas.clipRect(Rect.fromLTWH(0, 0, size.width * reveal, size.height));
    for (final e in series.entries) {
      if (e.value.isEmpty) continue;
      final pts = e.value.map(map).toList();
      final color = colors[e.key]!;
      final line = _smooth(pts);
      final fill = Path.from(line)
        ..lineTo(pts.last.dx, size.height)
        ..lineTo(pts.first.dx, size.height)
        ..close();
      canvas.drawPath(
        fill,
        Paint()
          ..shader = ui.Gradient.linear(Offset.zero, Offset(0, size.height), [
            color.withValues(alpha: 0.22),
            color.withValues(alpha: 0),
          ]),
      );
      canvas.drawPath(
        line,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = color,
      );
      final last = pts.last;
      canvas.drawCircle(last, 4.5, Paint()..color = color);
      canvas.drawCircle(
        last,
        4.5,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = const Color(0xFFFFFFFF),
      );
    }
    canvas.restore();
  }

  /// Monotone-ish smoothing through the points (cubic between midpoints).
  Path _smooth(List<Offset> pts) {
    final path = Path()..moveTo(pts.first.dx, pts.first.dy);
    if (pts.length == 1) return path;
    for (var i = 0; i < pts.length - 1; i++) {
      final a = pts[i];
      final b = pts[i + 1];
      final mx = (a.dx + b.dx) / 2;
      path.cubicTo(mx, a.dy, mx, b.dy, b.dx, b.dy);
    }
    return path;
  }

  // Series lists are mutated in place by the controller: always repaint.
  @override
  bool shouldRepaint(_LinePainter oldDelegate) => true;
}
