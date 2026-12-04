import 'package:material_ui/material_ui.dart';

import '../../core/design/design.dart';

/// Per-product counts and the total. Keys: `count-<label>`, `count-total`
/// (on the [Text] holding the plain number).
class CountList extends StatelessWidget {
  const CountList({
    super.key,
    required this.counts,
    this.frozen = false,
    this.showHeader = true,
  });

  final Map<String, int> counts;
  final bool frozen;
  final bool showHeader;

  int get total => counts.values.fold(0, (a, b) => a + b);

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = BrandColors.of(context);
    final entries = counts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final max = entries.isEmpty || entries.first.value < 1
        ? 1
        : entries.first.value;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showHeader)
          Padding(
            padding: const EdgeInsets.only(bottom: Space.xs),
            child: Row(
              children: [
                Expanded(child: Text('Products', style: t.titleSmall)),
                if (frozen)
                  Tag(
                    'FROZEN',
                    color: c.accent,
                    filled: true,
                    icon: Icons.pause_rounded,
                  ),
              ],
            ),
          ),
        if (counts.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: Space.sm),
            child: Row(
              children: [
                Icon(
                  Icons.center_focus_weak_rounded,
                  size: 18,
                  color: c.inkSoft,
                ),
                const SizedBox(width: Space.xs),
                Text(
                  'Nothing counted yet',
                  style: t.bodyMedium?.copyWith(color: c.inkSoft),
                ),
              ],
            ),
          ),
        for (final e in entries)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(
              children: [
                Container(
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(
                    color: labelColor(e.key),
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: labelColor(e.key).withValues(alpha: 0.35),
                        blurRadius: 6,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: Space.sm),
                SizedBox(
                  width: 96,
                  child: Text(
                    productName(e.key, count: e.value),
                    style: t.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Expanded(
                  child: FillBar(
                    value: e.value / max,
                    color: labelColor(e.key).withValues(alpha: 0.85),
                    height: 6,
                  ),
                ),
                const SizedBox(width: Space.sm),
                SizedBox(
                  width: 32,
                  child: Text(
                    '${e.value}',
                    key: ValueKey('count-${e.key}'),
                    textAlign: TextAlign.right,
                    style: t.titleSmall?.copyWith(
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: Space.xxs),
        Divider(color: c.line),
        const SizedBox(height: Space.xxs),
        Row(
          children: [
            Expanded(child: Text('Total', style: t.titleMedium)),
            Text(
              '$total',
              key: const ValueKey('count-total'),
              style: t.titleMedium,
            ),
          ],
        ),
      ],
    );
  }
}
