import 'package:material_ui/material_ui.dart';

import '../../application/metrics_aggregator.dart';
import '../../core/design/design.dart';
import '../../domain/detector.dart';
import '../../domain/device.dart';
import '../format.dart';

/// Compact live metrics panel drawn over the camera preview: a dark glass
/// card with the headline numbers on top and details below.
class MetricsOverlay extends StatelessWidget {
  const MetricsOverlay({
    super.key,
    required this.metrics,
    this.engine,
    this.thermal,
    this.isDemo = false,
    this.isIOS = false,
  });

  final MetricsSnapshot metrics;
  final EngineReport? engine;
  final ThermalSample? thermal;
  final bool isDemo;
  final bool isIOS;

  List<(String, String)> get rows {
    final e = engine;
    final t = thermal;
    return [
      ('FPS', metrics.fps.toStringAsFixed(1)),
      (
        'p50 / p95',
        '${fmtMs(metrics.total.p50Ms)} / ${fmtMs(metrics.total.p95Ms)} ms',
      ),
      ('Inference p50', '${fmtMs(metrics.inference.p50Ms)} ms'),
      (
        'Dropped',
        '${metrics.dropped} (${(metrics.dropRate * 100).toStringAsFixed(1)}%)',
      ),
      if (e != null) ('Accelerator', engineLabel(e, isIOS: isIOS)),
      if (t != null && t.level != ThermalLevel.unknown)
        ('Thermal', t.level.label),
      if (t?.batteryTempC case final c?)
        ('Battery', '${c.toStringAsFixed(1)} °C'),
      if (t?.headroom case final h?) ('Headroom', h.toStringAsFixed(2)),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    const white = Colors.white;
    final faint = white.withValues(alpha: 0.62);
    const tabular = [FontFeature.tabularFigures()];
    final all = rows;
    final headline = all.take(2).toList();
    final details = all.skip(2).toList();
    // Bounded width: it sits in an unconstrained Positioned over the preview.
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 260),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: Brand.ink.withValues(alpha: 0.78),
          borderRadius: Radii.all(Radii.md),
          border: Border.all(color: white.withValues(alpha: 0.12)),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.insights_rounded,
                    size: 16,
                    color: Brand.yellow,
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      'Live metrics',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.labelMedium?.copyWith(
                        color: white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  if (isDemo) ...[
                    const SizedBox(width: Space.xs),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: Brand.warning,
                        borderRadius: Radii.all(Radii.pill),
                      ),
                      child: const Text(
                        'SIMULATED',
                        style: TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.w800,
                          color: Brand.ink,
                          letterSpacing: 0.4,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: Space.sm),
              Wrap(
                spacing: Space.md,
                runSpacing: Space.xs,
                children: [
                  for (final (label, value) in headline)
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          value,
                          style: text.titleMedium?.copyWith(
                            color: white,
                            fontWeight: FontWeight.w800,
                            fontFeatures: tabular,
                          ),
                        ),
                        Text(
                          label,
                          style: text.labelSmall?.copyWith(color: faint),
                        ),
                      ],
                    ),
                ],
              ),
              const SizedBox(height: Space.xs),
              Container(height: 1, color: white.withValues(alpha: 0.1)),
              const SizedBox(height: 6),
              for (final (label, value) in details)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 1.5),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 92,
                        child: Text(
                          label,
                          style: text.bodySmall?.copyWith(color: faint),
                        ),
                      ),
                      Flexible(
                        child: Text(
                          value,
                          style: text.bodySmall?.copyWith(
                            color: white,
                            fontWeight: FontWeight.w600,
                            fontFeatures: tabular,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
