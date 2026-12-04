import 'package:material_ui/material_ui.dart';

import '../../core/design/design.dart';
import '../../domain/entities/shelf_scan.dart';

/// Asks which shelf was just counted. Resolves to the picked shelf, or null
/// when dismissed.
Future<Shelf?> showSaveScanSheet(
  BuildContext context, {
  required List<Shelf> shelves,
  required int total,
}) => showModalBottomSheet<Shelf>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (_) => SaveScanSheet(shelves: shelves, total: total),
);

IconData categoryIcon(String category) => switch (category.toLowerCase()) {
  'beverages' => Icons.local_drink_rounded,
  'fruit' => Icons.eco_rounded,
  'housewares' => Icons.coffee_rounded,
  _ => Icons.shelves,
};

class SaveScanSheet extends StatelessWidget {
  const SaveScanSheet({super.key, required this.shelves, required this.total});

  final List<Shelf> shelves;
  final int total;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = BrandColors.of(context);
    final maxH = MediaQuery.sizeOf(context).height * 0.75;
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxH),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(Space.xl, 0, Space.xl, Space.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Save scan', style: t.headlineSmall),
                const SizedBox(height: Space.xxs),
                Text(
                  'Which shelf did you count? $total items go into its restock report.',
                  style: t.bodyMedium?.copyWith(color: c.inkSoft),
                ),
              ],
            ),
          ),
          if (shelves.isEmpty)
            Padding(
              padding: const EdgeInsets.all(Space.xl),
              child: Text(
                'No shelves set up yet.',
                style: t.bodyMedium?.copyWith(color: c.inkSoft),
              ),
            )
          else
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                padding: const EdgeInsets.fromLTRB(
                  Space.md,
                  0,
                  Space.md,
                  Space.xl,
                ),
                itemCount: shelves.length,
                separatorBuilder: (_, _) => const SizedBox(height: Space.xs),
                itemBuilder: (context, i) {
                  final s = shelves[i];
                  return AppCard(
                    key: ValueKey('save-shelf-${s.id}'),
                    shadow: false,
                    padding: const EdgeInsets.symmetric(
                      horizontal: Space.sm,
                      vertical: Space.sm,
                    ),
                    color: Theme.of(context).brightness == Brightness.dark
                        ? Colors.white.withValues(alpha: 0.04)
                        : Brand.background,
                    onTap: () => Navigator.of(context).pop(s),
                    child: Row(
                      children: [
                        IconBadge(categoryIcon(s.category), size: 42),
                        const SizedBox(width: Space.sm),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                s.name,
                                style: t.titleSmall,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              Text(
                                '${s.aisle} · holds ${s.capacity}',
                                style: t.bodySmall?.copyWith(color: c.inkSoft),
                              ),
                            ],
                          ),
                        ),
                        Icon(Icons.chevron_right_rounded, color: c.inkSoft),
                      ],
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}
