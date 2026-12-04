import 'package:material_ui/material_ui.dart';

import '../../app/app.dart';
import '../../app/app_state.dart';
import '../../application/scan_repository.dart';
import '../../core/design/design.dart';
import '../../domain/entities/shelf_scan.dart';
import '../../infrastructure/fake/demo_store.dart';
import '../illustrations/entrance.dart';

/// "Store" tab: the week at a glance, the restock report per shelf and the
/// latest scans. Rebuilds when the scan repository changes.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, this.onScan, this.onOpenHistory});

  /// Opens the camera ("Scan shelf").
  final VoidCallback? onScan;

  /// Switches to the History tab ("See all").
  final VoidCallback? onOpenHistory;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  /// How far the summary card rides up over the teal header.
  static const _overlap = 56.0;

  String? _category;

  /// Stats count up from zero once, right after the first frame.
  bool _appeared = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() => _appeared = true);
    });
  }

  void _open(ShelfScan scan) =>
      Navigator.of(context).pushNamed(Routes.scanDetail, arguments: scan);

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final repo = state.scans;
    return ListenableBuilder(
      listenable: repo,
      builder: (context, _) {
        final now = state.deps.clock();
        final c = BrandColors.of(context);
        final categories = repo.categories;
        final category = categories.contains(_category) ? _category : null;
        final hasScans = repo.scans.isNotEmpty;
        final shelves = [
          for (final s in repo.latestPerShelf())
            if (category == null || s.shelf.category == category) s,
        ];
        final recent = repo.recent(category: category, limit: 6);

        return SingleChildScrollView(
          key: const PageStorageKey('home-scroll'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              BrandHeader(
                eyebrow: _greeting(now),
                title: demoStoreName,
                subtitle: longDate(now),
                padding: const EdgeInsets.fromLTRB(
                  Space.xl,
                  Space.md,
                  Space.xl,
                  Space.xl + _overlap,
                ),
                trailing: _HeaderTags(
                  sample: repo.hasSampleData,
                  simulated: state.isDemo,
                  color: c,
                ),
                bottom: categories.isEmpty
                    ? null
                    : PillChipBar<String?>(
                        key: const ValueKey('home-categories'),
                        values: [null, ...categories],
                        selected: category,
                        labelOf: (v) => v ?? 'All',
                        onHeader: true,
                        onSelected: (v) => setState(() => _category = v),
                      ),
              ),
              Transform.translate(
                offset: const Offset(0, -_overlap),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: Space.xl),
                      child: hasScans
                          ? _WeekCard(repo: repo, now: now, appeared: _appeared)
                          : _EmptyStore(onScan: widget.onScan),
                    ),
                    if (hasScans) ...[
                      const SizedBox(height: Space.xl),
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: Space.xl),
                        child: SectionHeader('Shelf report'),
                      ),
                      if (shelves.isEmpty)
                        _Muted(
                          'No shelves scanned in ${category ?? 'this store'} yet.',
                        )
                      else
                        SizedBox(
                          // Grows with the text size so cards never clip.
                          height: 214 * textGrowth(context),
                          child: ListView.separated(
                            key: const ValueKey('shelf-report'),
                            scrollDirection: Axis.horizontal,
                            clipBehavior: Clip.none,
                            padding: const EdgeInsets.fromLTRB(
                              Space.xl,
                              0,
                              Space.xl,
                              Space.md,
                            ),
                            itemCount: shelves.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(width: Space.sm),
                            itemBuilder: (context, i) => FadeSlideIn(
                              key: ValueKey('shelf-in-${shelves[i].shelf.id}'),
                              index: i,
                              child: _ShelfReportCard(
                                key: ValueKey(
                                  'shelf-card-${shelves[i].shelf.id}',
                                ),
                                scan: shelves[i],
                                onTap: () => _open(shelves[i]),
                              ),
                            ),
                          ),
                        ),
                      const SizedBox(height: Space.sm),
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: Space.xl,
                        ),
                        child: SectionHeader(
                          'Recent scans',
                          action: 'See all',
                          onAction: widget.onOpenHistory,
                        ),
                      ),
                      if (recent.isEmpty)
                        _Muted('No scans in ${category ?? 'this store'} yet.'),
                      for (final (i, scan) in recent.indexed)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(
                            Space.xl,
                            0,
                            Space.xl,
                            Space.sm,
                          ),
                          child: FadeSlideIn(
                            key: ValueKey('scan-in-${scan.id}'),
                            index: i,
                            child: ScanCard(
                              key: ValueKey('scan-card-${scan.id}'),
                              scan: scan,
                              now: now,
                              onTap: () => _open(scan),
                            ),
                          ),
                        ),
                    ],
                    // Room for the "Scan shelf" button floating over the list.
                    const SizedBox(height: 48),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

String _greeting(DateTime now) => switch (now.hour) {
  < 12 => 'Good morning',
  < 18 => 'Good afternoon',
  _ => 'Good evening',
};

class _HeaderTags extends StatelessWidget {
  const _HeaderTags({
    required this.sample,
    required this.simulated,
    required this.color,
  });

  final bool sample;
  final bool simulated;
  final BrandColors color;

  @override
  Widget build(BuildContext context) {
    if (!sample && !simulated) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(left: Space.sm),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (sample)
            Tag(
              'Sample data',
              color: color.accent,
              filled: true,
              icon: Icons.auto_awesome_rounded,
            ),
          if (sample && simulated) const SizedBox(height: Space.xs),
          if (simulated)
            Tag(
              'Simulated engine',
              color: color.headerInk,
              surface: color.header,
              icon: Icons.science_outlined,
            ),
        ],
      ),
    );
  }
}

/// "This week" card: scans, items counted and minutes saved.
class _WeekCard extends StatelessWidget {
  const _WeekCard({
    required this.repo,
    required this.now,
    required this.appeared,
  });

  final ScanRepository repo;
  final DateTime now;
  final bool appeared;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = BrandColors.of(context);
    final scheme = Theme.of(context).colorScheme;
    final week = repo.week(now);
    int v(int x) => appeared ? x : 0;
    return AppCard(
      key: const ValueKey('week-card'),
      padding: const EdgeInsets.fromLTRB(
        Space.lg,
        Space.lg,
        Space.lg,
        Space.md,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text('This week', style: t.titleSmall)),
              Text(
                'Last 7 days',
                style: t.labelSmall?.copyWith(color: c.inkSoft),
              ),
            ],
          ),
          const SizedBox(height: Space.md),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: StatTile(
                  icon: Icons.center_focus_strong_rounded,
                  value: v(week.scans),
                  label: 'Scans',
                  color: scheme.primary,
                ),
              ),
              _VLine(color: c.line),
              Expanded(
                child: StatTile(
                  icon: Icons.inventory_2_rounded,
                  value: v(week.items),
                  label: 'Items counted',
                  color: c.warning,
                ),
              ),
              _VLine(color: c.line),
              Expanded(
                child: StatTile(
                  icon: Icons.timer_rounded,
                  value: v(week.timeSaved.inMinutes),
                  label: 'Minutes saved',
                  color: c.success,
                ),
              ),
            ],
          ),
          const SizedBox(height: Space.md),
          Row(
            children: [
              Icon(Icons.info_outline_rounded, size: 14, color: c.inkSoft),
              const SizedBox(width: Space.xxs),
              Expanded(
                child: Text(
                  'est. $manualSecondsPerItem s per item counted by hand',
                  style: t.bodySmall?.copyWith(color: c.inkSoft),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _VLine extends StatelessWidget {
  const _VLine({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    width: 1,
    height: 84,
    margin: const EdgeInsets.symmetric(horizontal: Space.sm),
    color: color,
  );
}

/// One shelf in the horizontal "Shelf report".
class _ShelfReportCard extends StatelessWidget {
  const _ShelfReportCard({super.key, required this.scan, required this.onTap});

  final ShelfScan scan;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = BrandColors.of(context);
    final fill = fillColor(context, scan.fillRate);
    return SizedBox(
      width: 172 * textGrowth(context),
      child: AppCard(
        onTap: onTap,
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ShelfThumbnail(scan: scan, size: 56),
                const Spacer(),
                Text(
                  '${(scan.fillRate * 100).round()}%',
                  style: t.titleLarge?.copyWith(
                    color: fill,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
            const SizedBox(height: Space.sm),
            Text(
              scan.shelf.name,
              style: t.titleSmall,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            Text(
              scan.shelf.aisle,
              style: t.bodySmall?.copyWith(color: c.inkSoft),
            ),
            const Spacer(),
            FillBar(value: scan.fillRate, height: 6),
            const SizedBox(height: Space.sm),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: scan.missingTotal > 0
                  ? Tag(
                      'Restock ${scan.missingTotal}',
                      color: fill,
                      icon: Icons.add_shopping_cart_rounded,
                    )
                  : Tag('Full', color: c.success, icon: Icons.check_rounded),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyStore extends StatelessWidget {
  const _EmptyStore({this.onScan});

  final VoidCallback? onScan;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = BrandColors.of(context);
    return AppCard(
      key: const ValueKey('home-empty'),
      padding: const EdgeInsets.all(Space.xl),
      child: Column(
        children: [
          const IconBadge(Icons.center_focus_strong_rounded, size: 64),
          const SizedBox(height: Space.md),
          Text(
            'No shelves counted yet',
            style: t.titleMedium,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: Space.xs),
          Text(
            'Point the camera at a shelf. StockLens counts every product in '
            'seconds, offline, and tells you what to restock.',
            style: t.bodyMedium?.copyWith(color: c.inkSoft),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: Space.lg),
          PrimaryButton(
            label: 'Scan your first shelf',
            icon: Icons.center_focus_strong_rounded,
            onPressed: onScan,
          ),
        ],
      ),
    );
  }
}

class _Muted extends StatelessWidget {
  const _Muted(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(Space.xl, 0, Space.xl, Space.md),
    child: Text(
      text,
      style: Theme.of(context).textTheme.bodyMedium
          ?.copyWith(color: BrandColors.of(context).inkSoft),
    ),
  );
}
