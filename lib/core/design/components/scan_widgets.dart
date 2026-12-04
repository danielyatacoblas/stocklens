import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../domain/entities/shelf_scan.dart';
import '../app_theme.dart';
import '../labels.dart';
import '../tokens.dart';
import 'controls.dart';
import 'surfaces.dart';

/// Mini illustration of a shelf: rows of products in their label colors,
/// as full as the scan. Deterministic per shelf so thumbnails stay stable.
class ShelfThumbnail extends StatelessWidget {
  const ShelfThumbnail({super.key, required this.scan, this.size = 64});

  final ShelfScan scan;
  final double size;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return ClipRRect(
      borderRadius: Radii.all(Radii.md),
      child: SizedBox.square(
        dimension: size,
        child: CustomPaint(painter: _ShelfPainter(scan, dark)),
      ),
    );
  }
}

class _ShelfPainter extends CustomPainter {
  _ShelfPainter(this.scan, this.dark);

  final ShelfScan scan;
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = dark ? const Color(0xFF1F2C32) : Brand.tealSoft,
    );
    final rng = math.Random(scan.shelf.id.hashCode);
    final board = Paint()
      ..color = dark ? const Color(0xFF3A4A52) : const Color(0xFFB9DADD);
    final labels = scan.shelf.planogram.keys.toList();
    const rows = 3;
    const perRow = 5;
    final slotW = size.width / perRow;
    final rowH = size.height / rows;
    final filled = (scan.fillRate * rows * perRow).round();
    var slot = 0;
    for (var r = 0; r < rows; r++) {
      final baseY = (r + 1) * rowH - 3;
      canvas.drawRect(Rect.fromLTWH(0, baseY, size.width, 3), board);
      for (var i = 0; i < perRow; i++, slot++) {
        if (slot >= filled) continue;
        final label = labels[(slot + r) % labels.length];
        final h = rowH * (0.5 + rng.nextDouble() * 0.3);
        final w = slotW * 0.62;
        final rect = Rect.fromLTWH(
          i * slotW + (slotW - w) / 2,
          baseY - h,
          w,
          h,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(rect, Radius.circular(w * 0.3)),
          Paint()..color = labelColor(label),
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _ShelfPainter old) =>
      old.scan != scan || old.dark != dark;
}

/// "Recent scans" card: thumbnail, shelf, date, count and restock tag.
class ScanCard extends StatelessWidget {
  const ScanCard({super.key, required this.scan, this.onTap, this.now});

  final ShelfScan scan;
  final VoidCallback? onTap;

  /// Reference time for "Today"/"Yesterday" labels.
  final DateTime? now;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = BrandColors.of(context);
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.all(Space.sm),
      child: Row(
        children: [
          ShelfThumbnail(scan: scan),
          const SizedBox(width: Space.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  scan.shelf.name,
                  style: t.titleSmall,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  '${scan.shelf.aisle} · ${relativeDay(scan.takenAt, now ?? DateTime.now())} ${hhmm(scan.takenAt)}',
                  style: t.bodySmall?.copyWith(color: c.inkSoft),
                ),
                const SizedBox(height: Space.xs),
                FillBar(value: scan.fillRate, height: 6),
              ],
            ),
          ),
          const SizedBox(width: Space.md),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text('${scan.total}', style: t.headlineSmall),
              Text('items', style: t.labelSmall?.copyWith(color: c.inkSoft)),
              if (scan.missingTotal > 0) ...[
                const SizedBox(height: 4),
                Tag(
                  '-${scan.missingTotal}',
                  color: fillColor(context, scan.fillRate),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

/// Small stat on a card: icon badge, animated value, label.
class StatTile extends StatelessWidget {
  const StatTile({
    super.key,
    required this.icon,
    required this.value,
    required this.label,
    this.suffix = '',
    this.color,
  });

  final IconData icon;
  final int value;
  final String label;
  final String suffix;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    // Read as one item ("12 Scans"), not as two loose strings.
    return MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          IconBadge(icon, color: color, size: 36),
          const SizedBox(height: Space.sm),
          AnimatedCount(
            value,
            suffix: suffix,
            style: t.titleLarge?.copyWith(fontWeight: FontWeight.w800),
          ),
          Text(
            label,
            style: t.bodySmall?.copyWith(
              color: BrandColors.of(context).inkSoft,
            ),
          ),
        ],
      ),
    );
  }
}
