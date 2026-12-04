import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../app_theme.dart';
import '../tokens.dart';

/// One bar: [value] (e.g. p50 ms) and an optional [high] whisker (p95).
class BarDatum {
  const BarDatum({
    required this.label,
    required this.value,
    required this.color,
    this.high,
    this.caption,
  });

  final String label;
  final double value;
  final double? high;
  final Color color;

  /// Small line under the label ("61 FPS").
  final String? caption;
}

/// Rounded vertical bars, one per accelerator, with value labels, an
/// optional p95 whisker and a growth animation. Lower is better for
/// latency, so the shortest bar gets a highlight ring when [highlightMin].
class AcceleratorBarChart extends StatelessWidget {
  const AcceleratorBarChart({
    super.key,
    required this.bars,
    this.unit = 'ms',
    this.height = 200,
    this.highlightMin = true,
    this.decimals = 1,
  });

  final List<BarDatum> bars;
  final String unit;
  final double height;
  final bool highlightMin;
  final int decimals;

  /// What screen readers hear instead of the painted bars:
  /// "CPU 14.2 ms, p95 19.8 ms, 61 FPS. GPU ... Lowest: GPU."
  String get semanticsLabel {
    String v(double x) => '${x.toStringAsFixed(decimals)} $unit';
    final parts = [
      for (final b in bars)
        [
          '${b.label} ${v(b.value)}',
          if (b.high != null) 'p95 ${v(b.high!)}',
          ?b.caption,
        ].join(', '),
    ];
    if (highlightMin && bars.length > 1) {
      final best = bars.reduce((a, b) => b.value < a.value ? b : a);
      parts.add('Lowest: ${best.label}');
    }
    return '${parts.join('. ')}.';
  }

  @override
  Widget build(BuildContext context) {
    if (bars.isEmpty) return SizedBox(height: height);
    return Semantics(
      container: true,
      label: semanticsLabel,
      child: ExcludeSemantics(child: _chart(context)),
    );
  }

  Widget _chart(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = BrandColors.of(context);
    final top = bars
        .map((b) => math.max(b.value, b.high ?? 0))
        .reduce(math.max);
    final scaleMax = top <= 0 ? 1.0 : top * 1.12;
    final minValue = bars.map((b) => b.value).reduce(math.min);
    const labelBand = 26.0;

    return SizedBox(
      height: height,
      child: Column(
        children: [
          Expanded(
            child: LayoutBuilder(
              builder: (context, box) {
                final plotH = box.maxHeight - labelBand;
                return Stack(
                  children: [
                    // Baseline + two faint guides.
                    for (final f in [0.0, 0.5, 1.0])
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: f * plotH,
                        child: Container(
                          height: 1,
                          color: f == 0
                              ? c.line
                              : c.line.withValues(alpha: 0.5),
                        ),
                      ),
                    Positioned.fill(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          for (final (i, b) in bars.indexed)
                            Expanded(
                              child: _Bar(
                                key: ValueKey('bar-${b.label}'),
                                datum: b,
                                plotHeight: plotH,
                                labelBand: labelBand,
                                scaleMax: scaleMax,
                                unit: unit,
                                decimals: decimals,
                                delay: i,
                                best:
                                    highlightMin &&
                                    bars.length > 1 &&
                                    b.value == minValue,
                                textStyle: t.labelLarge,
                                bestColor: c.accent,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
          const SizedBox(height: Space.xs),
          Row(
            children: [
              for (final b in bars)
                Expanded(
                  child: Column(
                    children: [
                      Text(
                        b.label,
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: t.labelLarge,
                      ),
                      if (b.caption != null)
                        Text(
                          b.caption!,
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: t.labelSmall?.copyWith(color: c.inkSoft),
                        ),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar({
    super.key,
    required this.datum,
    required this.plotHeight,
    required this.labelBand,
    required this.scaleMax,
    required this.unit,
    required this.decimals,
    required this.delay,
    required this.best,
    required this.textStyle,
    required this.bestColor,
  });

  final BarDatum datum;
  final double plotHeight;
  final double labelBand;
  final double scaleMax;
  final String unit;
  final int decimals;
  final int delay;
  final bool best;
  final TextStyle? textStyle;
  final Color bestColor;

  @override
  Widget build(BuildContext context) {
    final col = datum.color;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Motion.slow + Duration(milliseconds: 120 * delay),
      curve: Interval(math.min(0.3, delay * 0.12), 1, curve: Motion.curve),
      builder: (context, g, _) {
        final h = (datum.value / scaleMax * plotHeight * g).clamp(
          0.0,
          plotHeight,
        );
        final hi = datum.high == null
            ? null
            : (datum.high! / scaleMax * plotHeight * g).clamp(0.0, plotHeight);
        final valueBottom = math.max(h, hi ?? 0) + 6;
        return Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.bottomCenter,
          children: [
            if (hi != null && hi > h)
              Positioned(
                bottom: h,
                height: hi - h,
                child: Opacity(
                  opacity: g,
                  child: CustomPaint(
                    size: Size(14, hi - h),
                    painter: _WhiskerPainter(col),
                  ),
                ),
              ),
            Positioned(
              bottom: 0,
              child: Container(
                width: 34,
                height: h,
                decoration: BoxDecoration(
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(12),
                    bottom: Radius.circular(6),
                  ),
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [col, col.withValues(alpha: 0.65)],
                  ),
                  border: best
                      ? Border.all(color: bestColor, width: 2.5)
                      : null,
                  boxShadow: [
                    BoxShadow(
                      color: col.withValues(alpha: 0.28),
                      blurRadius: 12,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
              ),
            ),
            Positioned(
              bottom: math.min(valueBottom, plotHeight + labelBand - 22),
              child: Text(
                '${(datum.value * g).toStringAsFixed(decimals)} $unit',
                style: textStyle?.copyWith(
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// p95 whisker: a thin vertical line with a cap at the top.
class _WhiskerPainter extends CustomPainter {
  _WhiskerPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color.withValues(alpha: 0.7)
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    final cx = size.width / 2;
    canvas.drawLine(Offset(cx, 1), Offset(cx, size.height), p);
    canvas.drawLine(
      Offset(cx - size.width / 2 + 1, 1),
      Offset(cx + size.width / 2 - 1, 1),
      p,
    );
  }

  @override
  bool shouldRepaint(_WhiskerPainter old) => old.color != color;
}
