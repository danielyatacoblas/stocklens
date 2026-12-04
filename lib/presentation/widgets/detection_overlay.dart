import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/design/design.dart';
import '../../domain/entities/detection.dart';

/// Boxes in pixels for [detections] (normalized 0..1) over a [size] area.
List<Rect> boxRects(List<Detection> detections, Size size) => [
  for (final d in detections)
    () {
      final b = d.box.clamp01();
      return Rect.fromLTRB(
        b.left * size.width,
        b.top * size.height,
        b.right * size.width,
        b.bottom * size.height,
      );
    }(),
];

/// Draws one rounded box and one label pill per detection. Place it over
/// the preview with the same size (e.g. Positioned.fill in a Stack).
///
/// Boxes pop in (scale + fade) whenever the number of detections changes;
/// frame-to-frame jitter of the same objects does not replay the animation.
class DetectionOverlay extends StatelessWidget {
  const DetectionOverlay({super.key, required this.detections});

  final List<Detection> detections;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final size = constraints.biggest;
          if (!size.isFinite) return const SizedBox.shrink();
          final rects = boxRects(detections, size);
          return TweenAnimationBuilder<double>(
            key: ValueKey(detections.length),
            tween: Tween(begin: 0, end: 1),
            duration: Motion.slow,
            curve: Motion.curve,
            builder: (context, t, _) => Stack(
              clipBehavior: Clip.hardEdge,
              children: [
                Positioned.fill(
                  child: CustomPaint(
                    painter: DetectionPainter(detections, progress: t),
                  ),
                ),
                for (var i = 0; i < detections.length; i++)
                  Positioned(
                    left: rects[i].left + 4,
                    top: math.max(0, rects[i].top - 26),
                    child: Opacity(
                      opacity: _stagger(t, i, detections.length),
                      child: DetectionLabelChip(detection: detections[i]),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Per-item progress so boxes appear one after another.
double _stagger(double t, int i, int n) {
  if (n <= 1) return t;
  final start = (i / n) * 0.45;
  return ((t - start) / (1 - start)).clamp(0.0, 1.0);
}

class DetectionPainter extends CustomPainter {
  const DetectionPainter(this.detections, {this.progress = 1});

  final List<Detection> detections;

  /// Entrance animation, 0..1.
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final rects = boxRects(detections, size);
    for (var i = 0; i < rects.length; i++) {
      final p = Curves.easeOutBack.transform(
        _stagger(progress, i, rects.length),
      );
      if (p <= 0) continue;
      final color = labelColor(detections[i].label);
      final r = rects[i];
      final scale = 0.82 + 0.18 * p;
      final rect = Rect.fromCenter(
        center: r.center,
        width: r.width * scale,
        height: r.height * scale,
      );
      final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(10));
      final alpha = p.clamp(0.0, 1.0);
      canvas.drawRRect(
        rrect,
        Paint()..color = color.withValues(alpha: 0.16 * alpha),
      );
      canvas.drawRRect(
        rrect,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = color.withValues(alpha: alpha),
      );
      // Corner accents: short thicker strokes read as a "locked" target.
      final accent = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.5
        ..strokeCap = StrokeCap.round
        ..color = Colors.white.withValues(alpha: 0.85 * alpha);
      final k = math.min(14.0, math.min(rect.width, rect.height) * 0.25);
      for (final (c, dx, dy) in [
        (rect.topLeft, 1.0, 1.0),
        (rect.topRight, -1.0, 1.0),
        (rect.bottomLeft, 1.0, -1.0),
        (rect.bottomRight, -1.0, -1.0),
      ]) {
        final o = c + Offset(dx * 3, dy * 3);
        canvas.drawLine(o, o + Offset(dx * k, 0), accent);
        canvas.drawLine(o, o + Offset(0, dy * k), accent);
      }
    }
  }

  @override
  bool shouldRepaint(DetectionPainter oldDelegate) =>
      !identical(oldDelegate.detections, detections) ||
      oldDelegate.progress != progress;
}

/// "Bottle 91%" pill in the product color.
class DetectionLabelChip extends StatelessWidget {
  const DetectionLabelChip({super.key, required this.detection});

  final Detection detection;

  @override
  Widget build(BuildContext context) {
    final color = labelColor(detection.label);
    final ink = color.computeLuminance() > 0.5 ? Brand.ink : Colors.white;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: color,
        borderRadius: Radii.all(Radii.pill),
        boxShadow: const [
          BoxShadow(
            color: Color(0x33000000),
            blurRadius: 6,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        child: Text(
          '${productName(detection.label, count: 1)} ${(detection.score * 100).round()}%',
          style: TextStyle(
            fontSize: 11,
            color: ink,
            height: 1.2,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}
