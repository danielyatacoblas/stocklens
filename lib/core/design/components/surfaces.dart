import 'package:material_ui/material_ui.dart';

import '../a11y.dart';
import '../app_theme.dart';
import '../tokens.dart';

/// Teal header with large rounded bottom corners. Holds a title row and an
/// optional [bottom] (chips, search, stats) that sits on the teal.
class BrandHeader extends StatelessWidget {
  const BrandHeader({
    super.key,
    required this.title,
    this.eyebrow,
    this.subtitle,
    this.leading,
    this.trailing,
    this.bottom,
    this.padding = const EdgeInsets.fromLTRB(
      Space.xl,
      Space.md,
      Space.xl,
      Space.xl,
    ),
  });

  final String title;

  /// Small line above the title ("Good morning").
  final String? eyebrow;
  final String? subtitle;
  final Widget? leading;
  final Widget? trailing;
  final Widget? bottom;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final c = BrandColors.of(context);
    final t = Theme.of(context).textTheme;
    return Container(
      decoration: BoxDecoration(
        color: c.header,
        borderRadius: const BorderRadius.vertical(
          bottom: Radius.circular(Radii.header),
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: padding,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              LayoutBuilder(
                builder: (context, box) => Row(
                  children: [
                    if (leading != null) ...[
                      leading!,
                      const SizedBox(width: Space.sm),
                    ],
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (eyebrow != null)
                            Text(
                              eyebrow!,
                              style: t.bodyMedium?.copyWith(color: c.headerInk),
                            ),
                          Semantics(
                            header: true,
                            child: Text(
                              title,
                              style: t.headlineSmall?.copyWith(
                                color: c.headerInk,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (subtitle != null) ...[
                            const SizedBox(height: Space.xxs),
                            Text(
                              subtitle!,
                              style: t.bodyMedium?.copyWith(color: c.headerInk),
                            ),
                          ],
                        ],
                      ),
                    ),
                    if (trailing != null)
                      ConstrainedBox(
                        constraints: BoxConstraints(
                          // Only with large text: keeps room for the title.
                          maxWidth: textGrowth(context) > 1
                              ? box.maxWidth * 0.45
                              : double.infinity,
                        ),
                        child: trailing,
                      ),
                  ],
                ),
              ),
              if (bottom != null) ...[
                const SizedBox(height: Space.lg),
                bottom!,
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// White rounded card with a soft shadow. Tappable when [onTap] is set.
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(Space.md),
    this.radius = Radii.lg,
    this.color,
    this.shadow = true,
  });

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsets padding;
  final double radius;
  final Color? color;
  final bool shadow;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final c = BrandColors.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: color ?? c.card,
        borderRadius: Radii.all(radius),
        boxShadow: shadow && !dark ? Shadows.soft : Shadows.none,
        border: dark ? Border.all(color: c.line) : null,
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: Radii.all(radius),
          onTap: onTap,
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}

/// Section title with an optional action ("See all").
class SectionHeader extends StatelessWidget {
  const SectionHeader(this.title, {super.key, this.action, this.onAction});

  final String title;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: Space.sm),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              header: true,
              child: Text(
                title,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
          ),
          if (action != null)
            TextButton(onPressed: onAction, child: Text(action!)),
        ],
      ),
    );
  }
}

/// [lead] fills the row; [trail] keeps its natural width. With large text
/// [trail] is capped at half the row and wraps, so nothing overflows.
class SplitRow extends StatelessWidget {
  const SplitRow({
    super.key,
    required this.lead,
    required this.trail,
    this.gap = 0,
    this.crossAxisAlignment = CrossAxisAlignment.center,
  });

  final Widget lead;
  final Widget trail;
  final double gap;
  final CrossAxisAlignment crossAxisAlignment;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => Row(
      crossAxisAlignment: crossAxisAlignment,
      children: [
        Expanded(child: lead),
        SizedBox(width: gap),
        ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: textGrowth(context) > 1
                ? box.maxWidth / 2
                : double.infinity,
          ),
          child: trail,
        ),
      ],
    ),
  );
}

/// Rounded tinted square with an icon, used in stat tiles and list rows.
class IconBadge extends StatelessWidget {
  const IconBadge(this.icon, {super.key, this.color, this.size = 40});

  final IconData icon;
  final Color? color;
  final double size;

  @override
  Widget build(BuildContext context) {
    final col = color ?? Theme.of(context).colorScheme.primary;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: col.withValues(alpha: 0.14),
        borderRadius: Radii.all(size * 0.32),
      ),
      child: Icon(icon, color: col, size: size * 0.52),
    );
  }
}

/// Small rounded label ("SAMPLE DATA", "Restock 12").
///
/// Tinted tags keep their text at AA contrast (4.5:1) on the tint: the text
/// color is nudged darker (light theme) or lighter (dark theme) when needed.
/// [surface] is what the tag sits on; by default the worse of the page
/// background and the card color.
class Tag extends StatelessWidget {
  const Tag(
    this.text, {
    super.key,
    this.color,
    this.filled = false,
    this.icon,
    this.surface,
  });

  final String text;
  final Color? color;
  final bool filled;
  final IconData? icon;
  final Color? surface;

  static const _tint = 0.12;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final col = color ?? theme.colorScheme.primary;
    Color bg;
    Color fg;
    BoxBorder? border;
    if (filled) {
      bg = col;
      fg = col.computeLuminance() > 0.5 ? Brand.ink : Colors.white;
    } else {
      final dark = theme.brightness == Brightness.dark;
      final base =
          surface ??
          (dark ? BrandColors.of(context).card : theme.scaffoldBackgroundColor);
      bg = col.withValues(alpha: _tint);
      fg = readableOn(col, Color.alphaBlend(bg, base));
      if (contrastRatio(fg, Color.alphaBlend(bg, base)) < 4.5) {
        // The tint itself costs too much contrast (white on teal): outline.
        bg = Colors.transparent;
        fg = readableOn(col, base);
        border = Border.all(color: col.withValues(alpha: 0.5));
      }
    }
    return Container(
      // The 1 dp outline replaces 1 dp of padding: same size either way.
      padding: border == null
          ? const EdgeInsets.symmetric(horizontal: 10, vertical: 4)
          : const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        border: border,
        borderRadius: Radii.all(Radii.pill),
      ),
      // Wrap, not Row: with large text the label wraps instead of
      // overflowing.
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 14, color: fg),
            const SizedBox(width: 4),
          ],
          Text(
            text,
            style: theme.textTheme.labelSmall?.copyWith(
              color: fg,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}
