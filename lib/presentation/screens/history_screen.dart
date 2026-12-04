import 'package:material_ui/material_ui.dart';

import '../../app/app.dart';
import '../../app/app_state.dart';
import '../../application/scan_repository.dart';
import '../../core/design/design.dart';
import '../../domain/entities/shelf_scan.dart';
import '../illustrations/entrance.dart';

/// "History" tab: a month calendar with a dot on every day that has scans,
/// and the scans of the selected day below it.
class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  static const _overlap = 40.0;

  /// Null until the user picks: defaults to today (the app clock).
  DateTime? _selected;
  DateTime? _month;

  static int _monthIndex(DateTime d) => d.year * 12 + d.month - 1;

  void _select(DateTime day, DateTime month) => setState(() {
    _selected = day;
    if (_monthIndex(day) != _monthIndex(month)) {
      _month = DateTime(day.year, day.month);
    }
  });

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
        final today = dayOf(now);
        final selected = _selected ?? today;
        final month = _month ?? DateTime(today.year, today.month);
        final canNext = _monthIndex(month) < _monthIndex(today);
        final inMonth = repo.scans
            .where((s) => _monthIndex(s.takenAt) == _monthIndex(month))
            .length;
        final dayScans = repo.onDay(selected);
        final t = Theme.of(context).textTheme;
        final c = BrandColors.of(context);

        return SingleChildScrollView(
          key: const PageStorageKey('history-scroll'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              BrandHeader(
                eyebrow: 'Scan calendar',
                title: 'History',
                subtitle: inMonth == 0
                    ? 'No scans this month'
                    : '$inMonth ${inMonth == 1 ? 'scan' : 'scans'} in ${monthNames[month.month - 1]}',
                padding: const EdgeInsets.fromLTRB(
                  Space.xl,
                  Space.md,
                  Space.xl,
                  Space.lg + _overlap,
                ),
                bottom: Row(
                  children: [
                    _MonthButton(
                      key: const ValueKey('history-prev'),
                      icon: Icons.chevron_left_rounded,
                      tooltip: 'Previous month',
                      onPressed: () => setState(
                        () => _month = DateTime(month.year, month.month - 1),
                      ),
                    ),
                    Expanded(
                      child: AnimatedSwitcher(
                        duration: Motion.normal,
                        child: Text(
                          '${monthNames[month.month - 1]} ${month.year}',
                          key: ValueKey(_monthIndex(month)),
                          textAlign: TextAlign.center,
                          style: t.titleMedium?.copyWith(color: c.headerInk),
                        ),
                      ),
                    ),
                    _MonthButton(
                      key: const ValueKey('history-next'),
                      icon: Icons.chevron_right_rounded,
                      tooltip: 'Next month',
                      onPressed: canNext
                          ? () => setState(
                              () => _month = DateTime(
                                month.year,
                                month.month + 1,
                              ),
                            )
                          : null,
                    ),
                  ],
                ),
              ),
              Transform.translate(
                offset: const Offset(0, -_overlap),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: Space.xl),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      AppCard(
                        padding: const EdgeInsets.fromLTRB(
                          Space.sm,
                          Space.md,
                          Space.sm,
                          Space.sm,
                        ),
                        child: Column(
                          children: [
                            MonthCalendar(
                              key: const ValueKey('history-calendar'),
                              month: month,
                              selected: selected,
                              today: today,
                              marked: repo.scanDays,
                              onSelect: (d) => _select(d, month),
                            ),
                            const SizedBox(height: Space.xs),
                            const _Legend(),
                          ],
                        ),
                      ),
                      const SizedBox(height: Space.xl),
                      _DaySummary(day: selected, now: now, scans: dayScans),
                      const SizedBox(height: Space.md),
                      if (dayScans.isEmpty)
                        _EmptyDay(day: selected, today: today)
                      else
                        for (final (i, scan) in dayScans.indexed)
                          Padding(
                            padding: const EdgeInsets.only(bottom: Space.sm),
                            child: FadeSlideIn(
                              key: ValueKey('history-in-${scan.id}'),
                              index: i,
                              child: ScanCard(
                                key: ValueKey('history-scan-${scan.id}'),
                                scan: scan,
                                now: now,
                                onTap: () => _open(scan),
                              ),
                            ),
                          ),
                      // Room for the floating "Scan shelf" button.
                      const SizedBox(height: 48),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _MonthButton extends StatelessWidget {
  const _MonthButton({
    super.key,
    required this.icon,
    required this.tooltip,
    this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final ink = BrandColors.of(context).headerInk;
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      icon: Icon(icon),
      style: IconButton.styleFrom(
        backgroundColor: ink.withValues(alpha: 0.16),
        foregroundColor: ink,
        disabledBackgroundColor: ink.withValues(alpha: 0.06),
        disabledForegroundColor: ink.withValues(alpha: 0.35),
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend();

  @override
  Widget build(BuildContext context) {
    final c = BrandColors.of(context);
    final scheme = Theme.of(context).colorScheme;
    final style = Theme.of(context).textTheme.labelSmall
        ?.copyWith(color: c.inkSoft);
    Widget item(Widget mark, String text) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        mark,
        const SizedBox(width: 6),
        Text(text, style: style),
      ],
    );
    Widget circle(double size, {Color? fill, Color? border}) => Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: fill,
        border: border == null ? null : Border.all(color: border, width: 1.6),
      ),
    );
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: Space.md,
      runSpacing: Space.xxs,
      children: [
        item(circle(6, fill: scheme.primary), 'Shelves scanned'),
        item(circle(12, fill: c.accent), 'Selected'),
        item(circle(12, border: scheme.primary), 'Today'),
      ],
    );
  }
}

/// Header of the selected day plus its totals.
class _DaySummary extends StatelessWidget {
  const _DaySummary({
    required this.day,
    required this.now,
    required this.scans,
  });

  final DateTime day;
  final DateTime now;
  final List<ShelfScan> scans;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = BrandColors.of(context);
    final scheme = Theme.of(context).colorScheme;
    final items = scans.fold(0, (a, s) => a + s.total);
    final restock = scans.fold(0, (a, s) => a + s.missingTotal);
    final rel = relativeDay(day, now);
    return Column(
      key: const ValueKey('day-summary'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: AnimatedSwitcher(
                duration: Motion.fast,
                child: Text(
                  longDate(day),
                  key: ValueKey(day),
                  style: t.titleMedium,
                ),
              ),
            ),
            if (rel == 'Today' || rel == 'Yesterday') Tag(rel),
          ],
        ),
        if (scans.isNotEmpty) ...[
          const SizedBox(height: Space.sm),
          AppCard(
            child: Row(
              children: [
                Expanded(
                  child: StatTile(
                    icon: Icons.center_focus_strong_rounded,
                    value: scans.length,
                    label: 'Scans',
                    color: scheme.primary,
                  ),
                ),
                Expanded(
                  child: StatTile(
                    icon: Icons.inventory_2_rounded,
                    value: items,
                    label: 'Items counted',
                    color: c.warning,
                  ),
                ),
                Expanded(
                  child: StatTile(
                    icon: Icons.add_shopping_cart_rounded,
                    value: restock,
                    label: 'To restock',
                    color: restock > 0 ? c.danger : c.success,
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _EmptyDay extends StatelessWidget {
  const _EmptyDay({required this.day, required this.today});

  final DateTime day;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = BrandColors.of(context);
    final future = day.isAfter(today);
    return AppCard(
      key: const ValueKey('history-empty'),
      padding: const EdgeInsets.all(Space.xl),
      child: Column(
        children: [
          IconBadge(
            future ? Icons.event_rounded : Icons.event_busy_rounded,
            color: c.inkSoft,
            size: 52,
          ),
          const SizedBox(height: Space.md),
          Text(
            future ? 'Nothing here yet' : 'No scans on this day',
            style: t.titleSmall,
          ),
          const SizedBox(height: Space.xxs),
          Text(
            future
                ? 'This day has not happened yet.'
                : 'Days with a dot have scans. Pick one, or scan a shelf now.',
            style: t.bodyMedium?.copyWith(color: c.inkSoft),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
