import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../core/design/design.dart';
import '../../domain/accelerator.dart';
import '../../domain/device.dart';
import '../../domain/entities/benchmark_run.dart';
import '../format.dart';
import 'accelerator_selector.dart';

/// Benchmark results: one card per accelerator run, with the headline p50,
/// the speed-up vs CPU and a grid of secondary metrics.
class ResultsTable extends StatelessWidget {
  const ResultsTable({super.key, required this.session, this.isIOS = false});

  final BenchmarkSession session;
  final bool isIOS;

  /// Metric names, in display order (the headline p50 comes first).
  static const columns = [
    'Accelerator',
    'p50 ms',
    'p95 ms',
    'FPS',
    'Infer p50',
    'Δ°C',
    'Peak thermal',
    'Parity',
    'Battery',
  ];

  @override
  Widget build(BuildContext context) {
    final ok = session.runs.where((r) => !r.failed && r.frames > 0).toList();
    final fastest = ok.isEmpty
        ? null
        : ok.reduce((a, b) => a.total.p50Ms <= b.total.p50Ms ? a : b);
    final cpu = ok
        .where((r) => r.engine?.active == AcceleratorKind.cpu)
        .firstOrNull;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, r) in session.runs.indexed) ...[
          if (i > 0) const SizedBox(height: Space.sm),
          RunResultCard(
            run: r,
            isIOS: isIOS,
            fastest: ok.length > 1 && identical(r, fastest),
            cpuBaseline: cpu,
          ),
        ],
      ],
    );
  }
}

class RunResultCard extends StatelessWidget {
  const RunResultCard({
    super.key,
    required this.run,
    this.isIOS = false,
    this.fastest = false,
    this.cpuBaseline,
  });

  final BenchmarkRun run;
  final bool isIOS;
  final bool fastest;

  /// CPU run of the same session, for the speed-up line.
  final BenchmarkRun? cpuBaseline;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final t = theme.textTheme;
    final c = BrandColors.of(context);
    final r = run;
    final e = r.engine;
    final shown = e?.active ?? r.requested;
    final color = acceleratorColor(shown.index, theme.brightness);
    final noData = r.failed && r.frames == 0;
    String num(String Function() f) => noData ? '—' : f();

    String? note;
    if (r.failed) {
      note = 'failed: ${r.error}';
    } else if (e != null && e.narrowedToCpu) {
      note = 'requested ${r.requested.label(isIOS: isIOS)}, ran on CPU';
    }

    final parity = switch (e) {
      final e?
          when e.active != AcceleratorKind.cpu && e.parityDeviation != null =>
        '${(e.parityDeviation! * 100).toStringAsFixed(2)}%'
            '${switch (e.parityAgrees) {
              true => ' ✓',
              false => ' ✗',
              null => '',
            }}',
      _ => '—',
    };

    String? speedup;
    final base = cpuBaseline;
    if (!noData && base != null && !identical(base, r) && r.total.p50Ms > 0) {
      speedup =
          '${(base.total.p50Ms / r.total.p50Ms).toStringAsFixed(1)}× faster than CPU';
    }

    final metrics = <(String, String, Color?)>[
      ('p95 ms', num(() => fmtMs(r.total.p95Ms)), null),
      ('FPS', num(() => r.fps.toStringAsFixed(1)), null),
      ('Infer p50', num(() => fmtMs(r.inference.p50Ms)), null),
      (
        'Δ°C',
        r.batteryDeltaC == null ? '—' : fmtSigned(r.batteryDeltaC!),
        null,
      ),
      (
        'Peak thermal',
        r.peakThermal == ThermalLevel.unknown ? '—' : r.peakThermal.label,
        null,
      ),
      (
        'Parity',
        parity,
        e?.parityAgrees == false
            ? c.danger
            : (e?.parityAgrees == true ? c.success : null),
      ),
      ('Battery', 'manual', c.inkSoft),
    ];

    return AppCard(
      padding: const EdgeInsets.all(Space.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              IconBadge(acceleratorIcon(shown), color: color, size: 40),
              const SizedBox(width: Space.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      e == null
                          ? r.requested.label(isIOS: isIOS)
                          : engineLabel(e, isIOS: isIOS),
                      style: t.titleSmall,
                    ),
                    if (note != null)
                      Text(
                        note,
                        style: t.bodySmall?.copyWith(
                          color: r.failed ? c.danger : c.inkSoft,
                        ),
                      ),
                    if (speedup != null)
                      Text(
                        speedup,
                        style: t.bodySmall?.copyWith(color: c.inkSoft),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: Space.xs),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Text(
                        num(() => fmtMs(r.total.p50Ms)),
                        style: t.headlineSmall?.copyWith(color: color),
                      ),
                      const SizedBox(width: 3),
                      Text(
                        'ms',
                        style: t.labelMedium?.copyWith(color: c.inkSoft),
                      ),
                    ],
                  ),
                  Text(
                    'p50 latency',
                    style: t.labelSmall?.copyWith(color: c.inkSoft),
                  ),
                  if (fastest) ...[
                    const SizedBox(height: Space.xxs),
                    Tag(
                      'Fastest',
                      color: c.accent,
                      filled: true,
                      icon: Icons.emoji_events_rounded,
                    ),
                  ],
                ],
              ),
            ],
          ),
          const SizedBox(height: Space.sm),
          LayoutBuilder(
            builder: (context, box) {
              final cols = box.maxWidth >= 560
                  ? 7
                  : (box.maxWidth >= 300 ? 4 : 3);
              const gap = Space.xs;
              final w = (box.maxWidth - gap * (cols - 1)) / cols;
              return Wrap(
                spacing: gap,
                runSpacing: gap,
                children: [
                  for (final (label, value, tint) in metrics)
                    SizedBox(
                      width: w,
                      child: _MetricTile(
                        label: label,
                        value: value,
                        tint: tint,
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({required this.label, required this.value, this.tint});

  final String label;
  final String value;
  final Color? tint;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = BrandColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: Space.xs,
        vertical: Space.xs,
      ),
      decoration: BoxDecoration(
        color: dark ? Colors.white.withValues(alpha: 0.04) : Brand.background,
        borderRadius: Radii.all(Radii.sm),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: t.labelLarge?.copyWith(
              color: tint,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: t.labelSmall?.copyWith(color: c.inkSoft),
          ),
        ],
      ),
    );
  }
}
