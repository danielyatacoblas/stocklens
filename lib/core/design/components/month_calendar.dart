import 'package:material_ui/material_ui.dart';

import '../app_theme.dart';
import '../labels.dart';
import '../tokens.dart';

const weekdayNames = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];

/// "Thursday, 3 December".
String longDate(DateTime t) =>
    '${weekdayNames[t.weekday - 1]}, ${t.day} ${monthNames[t.month - 1]}';

/// Month grid, Monday first. Pure: the caller owns the month, the selected
/// day and what happens on tap.
///
/// - [marked] days get a dot (days with scans).
/// - [selected] is a yellow filled circle, [today] a teal outline.
/// - Leading/trailing days of the neighbour months are faded but tappable.
class MonthCalendar extends StatelessWidget {
  const MonthCalendar({
    super.key,
    required this.month,
    this.selected,
    this.marked = const {},
    this.today,
    this.onSelect,
  });

  /// Any day of the month to show.
  final DateTime month;
  final DateTime? selected;
  final Set<DateTime> marked;
  final DateTime? today;
  final ValueChanged<DateTime>? onSelect;

  static const _letters = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

  static int _key(DateTime d) => d.year * 10000 + d.month * 100 + d.day;

  /// Every day shown in the grid for [month] (whole weeks, Monday first).
  static List<DateTime> gridDays(DateTime month) {
    final first = DateTime(month.year, month.month);
    final offset = first.weekday - 1;
    final inMonth = DateTime(month.year, month.month + 1, 0).day;
    final rows = ((offset + inMonth) / 7).ceil();
    return [
      for (var i = 0; i < rows * 7; i++)
        DateTime(month.year, month.month, 1 - offset + i),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = BrandColors.of(context);
    final days = gridDays(month);
    final marks = {for (final d in marked) _key(d)};
    final sel = selected == null ? null : _key(selected!);
    final now = today == null ? null : _key(today!);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            for (final l in _letters)
              Expanded(
                child: Center(
                  child: Text(
                    l,
                    style: t.labelSmall?.copyWith(
                      color: c.inkSoft,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: Space.xs),
        AnimatedSwitcher(
          duration: Motion.normal,
          switchInCurve: Motion.curve,
          child: Column(
            key: ValueKey(_key(DateTime(month.year, month.month))),
            children: [
              for (var r = 0; r < days.length ~/ 7; r++)
                Row(
                  children: [
                    for (final d in days.sublist(r * 7, r * 7 + 7))
                      Expanded(
                        child: _DayCell(
                          key: ValueKey(
                            'calendar-day-${d.year}-${d.month}-${d.day}',
                          ),
                          day: d,
                          inMonth: d.month == month.month,
                          selected: _key(d) == sel,
                          today: _key(d) == now,
                          marked: marks.contains(_key(d)),
                          onTap: onSelect == null ? null : () => onSelect!(d),
                        ),
                      ),
                  ],
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    super.key,
    required this.day,
    required this.inMonth,
    required this.selected,
    required this.today,
    required this.marked,
    this.onTap,
  });

  final DateTime day;
  final bool inMonth;
  final bool selected;
  final bool today;
  final bool marked;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = BrandColors.of(context);
    final scheme = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    final fade = inMonth ? 1.0 : 0.35;
    final fg = selected
        ? c.accentInk
        : scheme.onSurface.withValues(alpha: fade);
    // One node per day: the full date, not the bare number painted inside.
    return Semantics(
      container: true,
      button: true,
      selected: selected,
      label: [
        longDate(day),
        if (today) 'today',
        if (marked) 'has scans',
      ].join(', '),
      onTap: onTap,
      excludeSemantics: true,
      child: InkResponse(
        onTap: onTap,
        radius: 22,
        child: SizedBox(
          height: 48,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AnimatedScale(
                scale: selected ? 1 : 0.9,
                duration: Motion.normal,
                curve: Motion.emphasized,
                child: AnimatedContainer(
                  duration: Motion.fast,
                  curve: Motion.curve,
                  width: 36,
                  height: 36,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: selected ? c.accent : c.accent.withValues(alpha: 0),
                    border: Border.all(
                      color: today
                          ? scheme.primary
                          : scheme.primary.withValues(alpha: 0),
                      width: 1.8,
                    ),
                  ),
                  child: Text(
                    '${day.day}',
                    style: t.labelLarge?.copyWith(
                      color: fg,
                      fontWeight: selected || today
                          ? FontWeight.w800
                          : FontWeight.w600,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 3),
              AnimatedContainer(
                duration: Motion.fast,
                width: marked ? 5 : 0,
                height: 5,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: scheme.primary.withValues(alpha: fade),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
