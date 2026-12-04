import 'package:material_ui/material_ui.dart';

import '../a11y.dart';
import '../app_theme.dart';
import '../tokens.dart';

/// Pill-shaped filter chip. Selected = yellow accent.
class PillChip extends StatelessWidget {
  const PillChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
    this.onHeader = false,
    this.enabled = true,
    this.semanticLabel,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;

  /// Styled for the teal header (translucent white when not selected).
  final bool onHeader;
  final bool enabled;

  /// What screen readers announce instead of [label] ("Theme: Dark").
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final c = BrandColors.of(context);
    final scheme = Theme.of(context).colorScheme;
    final bg = selected
        ? c.accent
        : onHeader
        ? Colors.white.withValues(alpha: 0.16)
        : c.card;
    final fg = selected
        ? c.accentInk
        : onHeader
        ? Colors.white
        : scheme.onSurface;
    // The pill stays 40 dp tall; TapTarget adds empty room up to 48 x 48 and
    // the Semantics container makes that whole area the button.
    return Semantics(
      container: true,
      button: true,
      selected: selected,
      enabled: enabled,
      label: semanticLabel,
      excludeSemantics: semanticLabel != null,
      onTap: semanticLabel != null && enabled ? onTap : null,
      child: TapTarget(child: _pill(context, bg, fg)),
    );
  }

  Widget _pill(BuildContext context, Color bg, Color fg) {
    final c = BrandColors.of(context);
    return Opacity(
      opacity: enabled ? 1 : 0.45,
      child: AnimatedContainer(
        duration: Motion.fast,
        curve: Motion.curve,
        decoration: BoxDecoration(
          color: bg,
          borderRadius: Radii.all(Radii.pill),
          border: Border.all(
            color: selected || onHeader ? Colors.transparent : c.line,
          ),
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: Radii.all(Radii.pill),
            onTap: enabled ? onTap : null,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              // Wrap, not Row: with large text the label wraps instead of
              // overflowing the screen.
              child: Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (icon != null) ...[
                    Icon(icon, size: 18, color: fg),
                    const SizedBox(width: 6),
                  ],
                  Text(
                    label,
                    style: Theme.of(context).textTheme.labelLarge
                        ?.copyWith(color: fg),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Horizontally scrolling row of [PillChip]s with single selection.
class PillChipBar<T> extends StatelessWidget {
  const PillChipBar({
    super.key,
    required this.values,
    required this.selected,
    required this.labelOf,
    required this.onSelected,
    this.onHeader = false,
    this.padding = EdgeInsets.zero,
  });

  final List<T> values;
  final T selected;
  final String Function(T) labelOf;
  final ValueChanged<T> onSelected;
  final bool onHeader;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: padding,
      child: Row(
        children: [
          for (final v in values)
            Padding(
              padding: const EdgeInsets.only(right: Space.xs),
              child: PillChip(
                label: labelOf(v),
                selected: v == selected,
                onHeader: onHeader,
                onTap: () => onSelected(v),
              ),
            ),
        ],
      ),
    );
  }
}

/// Animated integer: counts up/down to [value] (micro-animation for counters).
class AnimatedCount extends StatelessWidget {
  const AnimatedCount(this.value, {super.key, this.style, this.suffix = ''});

  final int value;
  final TextStyle? style;
  final String suffix;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(end: value.toDouble()),
      duration: Motion.counter,
      curve: Motion.curve,
      builder: (context, v, _) => Text('${v.round()}$suffix', style: style),
    );
  }
}

/// Rounded progress bar that animates to [value] (0..1).
class FillBar extends StatelessWidget {
  const FillBar({super.key, required this.value, this.color, this.height = 8});

  final double value;
  final Color? color;
  final double height;

  @override
  Widget build(BuildContext context) {
    final c = BrandColors.of(context);
    final col = color ?? fillColor(context, value);
    return ClipRRect(
      borderRadius: Radii.all(Radii.pill),
      child: SizedBox(
        height: height,
        child: Stack(
          fit: StackFit.expand,
          children: [
            ColoredBox(color: c.line),
            TweenAnimationBuilder<double>(
              tween: Tween(end: value.clamp(0.0, 1.0)),
              duration: Motion.slow,
              curve: Motion.curve,
              builder: (context, v, _) => FractionallySizedBox(
                alignment: AlignmentDirectional.centerStart,
                widthFactor: v,
                child: ColoredBox(color: col),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Green when the shelf is well stocked, amber when low, red when empty-ish.
Color fillColor(BuildContext context, double fill) {
  final c = BrandColors.of(context);
  if (fill >= 0.8) return c.success;
  if (fill >= 0.6) return c.warning;
  return c.danger;
}

/// Big primary action (pill, teal), optionally with an icon.
class PrimaryButton extends StatelessWidget {
  const PrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.expand = true,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final b = icon == null
        ? FilledButton(onPressed: onPressed, child: Text(label))
        : FilledButton.icon(
            onPressed: onPressed,
            icon: Icon(icon),
            label: Text(label),
          );
    return expand ? SizedBox(width: double.infinity, child: b) : b;
  }
}
