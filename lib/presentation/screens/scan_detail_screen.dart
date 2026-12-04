import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/app_state.dart';
import '../../core/design/design.dart';
import '../../domain/entities/shelf_scan.dart';
import '../../infrastructure/export/shelf_report_export.dart';
import '../illustrations/entrance.dart';

/// Missing units per label, most missing first, then by label.
List<MapEntry<String, int>> _missingSorted(ShelfScan scan) =>
    scan.missing.entries.toList()..sort(
      (a, b) => b.value != a.value
          ? b.value.compareTo(a.value)
          : a.key.compareTo(b.key),
    );

/// One sentence a stocker can act on: "Bring 12 Bottles and 4 Cups."
String restockSentence(ShelfScan scan) {
  final missing = _missingSorted(scan);
  if (missing.isEmpty) return 'Shelf is full: nothing to restock.';
  final parts = [
    for (final e in missing) '${e.value} ${productName(e.key, count: e.value)}',
  ];
  final list = parts.length == 1
      ? parts.single
      : '${parts.sublist(0, parts.length - 1).join(', ')} and ${parts.last}';
  return 'Bring $list.';
}

/// Plain-text restock list for the clipboard: the [restockSentence], then one
/// "- Product: units" line per missing product, most missing first.
String restockClipboardText(ShelfScan scan) => [
  restockSentence(scan),
  for (final e in _missingSorted(scan))
    '- ${productName(e.key, count: 1)}: ${e.value}',
].join('\n');

/// Restock report for one shelf scan: how full it is, what is missing per
/// product, and how this shelf has trended over the last scans.
class ScanDetailScreen extends StatefulWidget {
  const ScanDetailScreen({super.key, required this.scan});

  final ShelfScan scan;

  @override
  State<ScanDetailScreen> createState() => _ScanDetailScreenState();
}

class _ScanDetailScreenState extends State<ScanDetailScreen> {
  static const _overlap = 64.0;

  /// The big counter starts at zero and counts up after the first frame.
  int _shown = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() => _shown = widget.scan.total);
    });
  }

  bool _exporting = false;

  Future<void> _copy() async {
    final messenger = ScaffoldMessenger.of(context);
    await Clipboard.setData(
      ClipboardData(text: restockClipboardText(widget.scan)),
    );
    messenger.showSnackBar(
      const SnackBar(content: Text('Restock list copied')),
    );
  }

  Future<void> _export(ShelfReportWriter writer) async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _exporting = true);
    try {
      final file = await writer.write(widget.scan, productName: productName);
      messenger.showSnackBar(
        SnackBar(content: Text('Report saved to ${file.path}')),
      );
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('Export failed: $e')));
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scan = widget.scan;
    // Works without an AppScope too (previews, widget tests).
    final state = context.getInheritedWidgetOfExactType<AppScope>()?.notifier;
    final now = state?.deps.clock() ?? scan.takenAt;
    final history = state?.scans.historyOf(scan.shelf.id) ?? [scan];
    final c = BrandColors.of(context);

    final sections = <Widget>[
      _HeroCard(scan: scan, shown: _shown),
      _RestockCard(
        scan: scan,
        onCopy: _copy,
        onExport: _exporting
            ? null
            : () => _export(
                state?.deps.reportWriter ?? const ShelfReportWriter(),
              ),
      ),
      _ProductsCard(scan: scan),
      _MetaRow(scan: scan),
      _TrendCard(scan: scan, history: history),
    ];

    return Scaffold(
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            BrandHeader(
              leading: IconButton(
                key: const ValueKey('detail-back'),
                tooltip: 'Back',
                onPressed: () => Navigator.maybePop(context),
                icon: const Icon(Icons.arrow_back_rounded),
                style: IconButton.styleFrom(
                  backgroundColor: c.headerInk.withValues(alpha: 0.16),
                  foregroundColor: c.headerInk,
                ),
              ),
              eyebrow: '${scan.shelf.aisle} · ${scan.shelf.category}',
              title: scan.shelf.name,
              subtitle:
                  '${relativeDay(scan.takenAt, now)} at ${hhmm(scan.takenAt)}',
              trailing: scan.isSample
                  ? Padding(
                      padding: const EdgeInsets.only(left: Space.sm),
                      child: Tag(
                        'Sample',
                        color: c.accent,
                        filled: true,
                        icon: Icons.auto_awesome_rounded,
                      ),
                    )
                  : null,
              padding: const EdgeInsets.fromLTRB(
                Space.md,
                Space.md,
                Space.xl,
                Space.xl + _overlap,
              ),
            ),
            Transform.translate(
              offset: const Offset(0, -_overlap),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: Space.xl),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final (i, s) in sections.indexed) ...[
                      if (i > 0) const SizedBox(height: Space.md),
                      FadeSlideIn(index: i, child: s),
                    ],
                    const SizedBox(height: Space.lg),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

String _status(double fill) => fill >= 0.8
    ? 'Well stocked'
    : fill >= 0.6
    ? 'Running low'
    : 'Restock now';

class _HeroCard extends StatelessWidget {
  const _HeroCard({required this.scan, required this.shown});

  final ShelfScan scan;
  final int shown;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = BrandColors.of(context);
    final fill = fillColor(context, scan.fillRate);
    final gauge = _FillGauge(value: scan.fillRate, color: fill, track: c.line);
    final numbers = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Items on shelf', style: t.labelLarge?.copyWith(color: c.inkSoft)),
        AnimatedCount(shown, style: t.displaySmall),
        Text(
          'of ${scan.shelf.capacity} capacity',
          style: t.bodyMedium?.copyWith(color: c.inkSoft),
        ),
        const SizedBox(height: Space.sm),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Tag(_status(scan.fillRate), color: fill),
        ),
      ],
    );
    // Large text: the gauge goes on top so the numbers get the full width.
    final stacked = textGrowth(context) >= 1.5;
    return AppCard(
      key: const ValueKey('detail-hero'),
      padding: const EdgeInsets.all(Space.lg),
      child: stacked
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(child: gauge),
                const SizedBox(height: Space.md),
                numbers,
              ],
            )
          : Row(
              children: [
                gauge,
                const SizedBox(width: Space.lg),
                Expanded(child: numbers),
              ],
            ),
    );
  }
}

/// Ring gauge that sweeps from 0 to [value] on first show.
class _FillGauge extends StatelessWidget {
  const _FillGauge({
    required this.value,
    required this.color,
    required this.track,
  });

  final double value;
  final Color color;
  final Color track;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final gauge = TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value),
      duration: Motion.counter,
      curve: Motion.curve,
      builder: (context, v, _) => SizedBox.square(
        dimension: 108,
        child: CustomPaint(
          painter: _RingPainter(value: v, color: color, track: track),
          child: Padding(
            padding: const EdgeInsets.all(Space.md),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '${(v * 100).round()}%',
                    style: t.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                  ),
                  Text(
                    'full',
                    style: t.labelSmall?.copyWith(
                      color: BrandColors.of(context).inkSoft,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    return Semantics(
      key: const ValueKey('fill-gauge'),
      container: true,
      label: 'Shelf fill',
      value: '${(value * 100).round()}% full',
      child: ExcludeSemantics(child: gauge),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({required this.value, required this.color, required this.track});

  final double value;
  final Color color;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 11.0;
    final rect = (Offset.zero & size).deflate(stroke / 2);
    final base = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, 0, math.pi * 2, false, base..color = track);
    if (value <= 0) return;
    canvas.drawArc(
      rect,
      -math.pi / 2,
      math.pi * 2 * value,
      false,
      base..color = color,
    );
  }

  @override
  bool shouldRepaint(covariant _RingPainter old) =>
      old.value != value || old.color != color || old.track != track;
}

class _RestockCard extends StatelessWidget {
  const _RestockCard({
    required this.scan,
    required this.onCopy,
    required this.onExport,
  });

  final ShelfScan scan;
  final VoidCallback onCopy;

  /// Null while a report is being saved.
  final VoidCallback? onExport;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = BrandColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final full = scan.missingTotal == 0;
    return AppCard(
      key: const ValueKey('restock-card'),
      color: Color.alphaBlend(
        (full ? c.success : c.accent).withValues(alpha: dark ? 0.14 : 0.2),
        c.card,
      ),
      shadow: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              IconBadge(
                full
                    ? Icons.check_circle_rounded
                    : Icons.local_shipping_rounded,
                color: full ? c.success : c.warning,
              ),
              const SizedBox(width: Space.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text('Restock list', style: t.titleSmall),
                        ),
                        if (!full)
                          Text(
                            '${scan.missingTotal} units',
                            style: t.labelLarge?.copyWith(color: c.inkSoft),
                          ),
                      ],
                    ),
                    const SizedBox(height: Space.xxs),
                    Text(
                      restockSentence(scan),
                      key: const ValueKey('restock-sentence'),
                      style: t.bodyLarge?.copyWith(fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: Space.sm),
          Wrap(
            spacing: Space.xs,
            runSpacing: Space.xs,
            children: [
              _ReportAction(
                key: const ValueKey('restock-copy'),
                icon: Icons.content_copy_rounded,
                label: 'Copy list',
                tooltip: 'Copy the restock list to the clipboard',
                onPressed: onCopy,
              ),
              _ReportAction(
                key: const ValueKey('restock-export'),
                icon: Icons.file_download_outlined,
                label: 'Export CSV',
                tooltip: 'Save this scan as a CSV file',
                onPressed: onExport,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Outlined pill action of the restock card. The theme gives it a 52 dp
/// height; the tooltip doubles as its screen reader label.
class _ReportAction extends StatelessWidget {
  const _ReportAction({
    super.key,
    required this.icon,
    required this.label,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final c = BrandColors.of(context);
    return Tooltip(
      message: tooltip,
      excludeFromSemantics: true,
      child: Semantics(
        label: tooltip,
        button: true,
        enabled: onPressed != null,
        excludeSemantics: true,
        onTap: onPressed,
        child: OutlinedButton.icon(
          onPressed: onPressed,
          icon: Icon(icon, size: 20),
          label: Text(label),
          style: OutlinedButton.styleFrom(
            foregroundColor: Theme.of(context).colorScheme.onSurface,
            backgroundColor: c.card.withValues(alpha: 0.6),
            side: BorderSide(color: c.line),
          ),
        ),
      ),
    );
  }
}

class _ProductsCard extends StatelessWidget {
  const _ProductsCard({required this.scan});

  final ShelfScan scan;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = BrandColors.of(context);
    final labels = [
      ...scan.shelf.planogram.keys,
      for (final l in scan.counts.keys)
        if (!scan.shelf.planogram.containsKey(l)) l,
    ];
    return AppCard(
      padding: const EdgeInsets.all(Space.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SplitRow(
            lead: Semantics(
              header: true,
              child: Text('Products', style: t.titleMedium),
            ),
            trail: Text(
              'counted / target',
              textAlign: TextAlign.end,
              style: t.labelSmall?.copyWith(color: c.inkSoft),
            ),
          ),
          for (final l in labels) ...[
            const SizedBox(height: Space.md),
            _ProductRow(
              key: ValueKey('product-row-$l'),
              label: l,
              counted: scan.counts[l] ?? 0,
              target: scan.shelf.planogram[l],
            ),
          ],
        ],
      ),
    );
  }
}

class _ProductRow extends StatelessWidget {
  const _ProductRow({
    super.key,
    required this.label,
    required this.counted,
    this.target,
  });

  final String label;
  final int counted;

  /// Null when the product is not part of the shelf's planogram.
  final int? target;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = BrandColors.of(context);
    final goal = target;
    final ratio = goal == null || goal == 0
        ? 1.0
        : (counted / goal).clamp(0.0, 1.0);
    final missing = goal == null ? 0 : math.max(0, goal - counted);
    return Row(
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: labelColor(label),
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: Space.sm),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SplitRow(
                lead: Text(
                  productName(label),
                  style: t.titleSmall,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                trail: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: '$counted',
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      TextSpan(
                        text: goal == null ? '' : ' / $goal',
                        style: TextStyle(color: c.inkSoft),
                      ),
                    ],
                  ),
                  textAlign: TextAlign.end,
                  style: t.bodyMedium,
                ),
              ),
              const SizedBox(height: 6),
              FillBar(
                value: ratio,
                height: 6,
                color: goal == null ? c.inkSoft : fillColor(context, ratio),
              ),
            ],
          ),
        ),
        const SizedBox(width: Space.md),
        SizedBox(
          width: 92,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerRight,
            child: goal == null
                ? Tag('Extra', color: c.inkSoft)
                : missing > 0
                ? Tag('Restock $missing', color: fillColor(context, ratio))
                : Tag('Full', color: c.success, icon: Icons.check_rounded),
          ),
        ),
      ],
    );
  }
}

class _MetaRow extends StatelessWidget {
  const _MetaRow({required this.scan});

  final ShelfScan scan;

  @override
  Widget build(BuildContext context) {
    final c = BrandColors.of(context);
    final secs = (scan.scanDuration.inMilliseconds / 1000).toStringAsFixed(1);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: _MetaTile(
                icon: Icons.memory_rounded,
                value: scan.accelerator,
                label: 'Accelerator',
                color: _accelColor(scan.accelerator),
              ),
            ),
            const SizedBox(width: Space.sm),
            Expanded(
              child: _MetaTile(
                icon: Icons.bolt_rounded,
                value: '$secs s',
                label: 'Scan time',
                color: c.warning,
              ),
            ),
            const SizedBox(width: Space.sm),
            Expanded(
              child: _MetaTile(
                icon: Icons.timer_rounded,
                value: '~${humanDuration(scan.timeSaved)}',
                label: 'Time saved',
                color: c.success,
              ),
            ),
          ],
        ),
        const SizedBox(height: Space.xs),
        Text(
          'Time saved is an estimate: $manualSecondsPerItem s per item counted by hand.',
          style: Theme.of(context).textTheme.bodySmall
              ?.copyWith(color: c.inkSoft),
        ),
      ],
    );
  }
}

Color _accelColor(String a) => a.contains('NPU')
    ? Brand.npu
    : a.contains('GPU')
    ? Brand.gpu
    : Brand.cpu;

class _MetaTile extends StatelessWidget {
  const _MetaTile({
    required this.icon,
    required this.value,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String value;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return AppCard(
      padding: const EdgeInsets.all(Space.sm),
      child: MergeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            IconBadge(icon, color: color, size: 32),
            const SizedBox(height: Space.xs),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(value, style: t.titleSmall, maxLines: 1),
            ),
            Text(
              label,
              style: t.labelSmall?.copyWith(
                color: BrandColors.of(context).inkSoft,
              ),
              maxLines: 1,
            ),
          ],
        ),
      ),
    );
  }
}

/// Totals of the last (up to) 7 scans of this shelf, oldest to newest; the
/// scan on screen is highlighted.
class _TrendCard extends StatelessWidget {
  const _TrendCard({required this.scan, required this.history});

  final ShelfScan scan;

  /// Newest first, as the repository returns it.
  final List<ShelfScan> history;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = BrandColors.of(context);
    final last = history.take(7).toList().reversed.toList();
    final cap = scan.shelf.capacity == 0 ? 1 : scan.shelf.capacity;
    return AppCard(
      key: const ValueKey('detail-trend'),
      padding: const EdgeInsets.all(Space.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SplitRow(
            lead: Semantics(
              header: true,
              child: Text('Trend', style: t.titleMedium),
            ),
            trail: Text(
              'Last ${last.length} ${last.length == 1 ? 'scan' : 'scans'}',
              textAlign: TextAlign.end,
              style: t.labelSmall?.copyWith(color: c.inkSoft),
            ),
          ),
          const SizedBox(height: Space.md),
          // One label with every value instead of painted bars and loose
          // numbers.
          Semantics(
            container: true,
            label: [
              'Items counted',
              for (final s in last)
                '${s.total} on ${s.takenAt.day}/${s.takenAt.month}',
            ].join(', '),
            child: ExcludeSemantics(child: _bars(context, last, cap)),
          ),
        ],
      ),
    );
  }

  Widget _bars(BuildContext context, List<ShelfScan> last, int cap) {
    final t = Theme.of(context).textTheme;
    final c = BrandColors.of(context);
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: Motion.slow,
          curve: Motion.curve,
          builder: (context, grow, _) => SizedBox(
            height: 84,
            child: CustomPaint(
              painter: _BarsPainter(
                values: [for (final s in last) s.total / cap],
                highlight: last.indexWhere((s) => s.id == scan.id),
                grow: grow,
                color: scheme.primary.withValues(alpha: 0.28),
                highlightColor: c.accent,
                guide: c.line,
              ),
            ),
          ),
        ),
        const SizedBox(height: Space.xs),
        Row(
          children: [
            for (final s in last)
              Expanded(
                child: Column(
                  children: [
                    Text(
                      '${s.total}',
                      style: t.labelSmall?.copyWith(
                        fontWeight: s.id == scan.id
                            ? FontWeight.w800
                            : FontWeight.w500,
                      ),
                    ),
                    Text(
                      '${s.takenAt.day}/${s.takenAt.month}',
                      style: t.labelSmall?.copyWith(color: c.inkSoft),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _BarsPainter extends CustomPainter {
  _BarsPainter({
    required this.values,
    required this.highlight,
    required this.grow,
    required this.color,
    required this.highlightColor,
    required this.guide,
  });

  /// 0..1 each.
  final List<double> values;
  final int highlight;
  final double grow;
  final Color color;
  final Color highlightColor;
  final Color guide;

  @override
  void paint(Canvas canvas, Size size) {
    // Dashed "full shelf" guide on top.
    final g = Paint()
      ..color = guide
      ..strokeWidth = 1;
    for (var x = 0.0; x < size.width; x += 8) {
      canvas.drawLine(
        Offset(x, 0.5),
        Offset(math.min(x + 4, size.width), 0.5),
        g,
      );
    }
    if (values.isEmpty) return;
    final slot = size.width / values.length;
    final w = math.min(28.0, slot * 0.56);
    for (var i = 0; i < values.length; i++) {
      final h = math.max(6.0, size.height * values[i].clamp(0.0, 1.0) * grow);
      final x = slot * i + (slot - w) / 2;
      final r = RRect.fromRectAndRadius(
        Rect.fromLTWH(x, size.height - h, w, h),
        Radius.circular(w / 2.6),
      );
      canvas.drawRRect(
        r,
        Paint()..color = i == highlight ? highlightColor : color,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _BarsPainter old) =>
      old.grow != grow ||
      old.values != values ||
      old.highlight != highlight ||
      old.color != color;
}
