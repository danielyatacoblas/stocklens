import 'package:material_ui/material_ui.dart';

import '../../app/app_state.dart';
import '../../core/design/design.dart';

/// Titled card used to group a screen section.
class SectionCard extends StatelessWidget {
  const SectionCard({
    super.key,
    required this.title,
    required this.child,
    this.icon,
    this.trailing,
    this.padding = const EdgeInsets.all(Space.md),
  });

  final String title;
  final Widget child;

  /// Optional tinted icon next to the title.
  final IconData? icon;
  final Widget? trailing;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return AppCard(
      padding: padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              if (icon != null) ...[
                IconBadge(icon!, size: 32),
                const SizedBox(width: Space.sm),
              ],
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(title, style: t.titleMedium),
                ),
              ),
              ?trailing,
            ],
          ),
          const SizedBox(height: Space.sm),
          child,
        ],
      ),
    );
  }
}

/// Coloured notice line (demo mode, source notes, errors).
class NoticeBanner extends StatelessWidget {
  const NoticeBanner({
    super.key,
    required this.text,
    this.icon = Icons.info_outline_rounded,
    this.error = false,
  });

  final String text;
  final IconData icon;
  final bool error;

  @override
  Widget build(BuildContext context) {
    final c = BrandColors.of(context);
    final col = error ? c.danger : c.warning;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: Space.sm, vertical: 10),
      decoration: BoxDecoration(
        color: col.withValues(alpha: 0.12),
        borderRadius: Radii.all(Radii.sm),
        border: Border.all(color: col.withValues(alpha: 0.28)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: col),
          const SizedBox(width: Space.xs),
          Expanded(
            child: Text(
              text,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurface,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 10 / 30 / 60 s pills, bound to [Settings.benchmarkDuration].
class DurationSelector extends StatelessWidget {
  const DurationSelector({
    super.key,
    required this.settings,
    this.enabled = true,
  });

  final Settings settings;
  final bool enabled;

  static const options = [10, 30, 60];

  @override
  Widget build(BuildContext context) {
    final current = settings.benchmarkDuration.inSeconds;
    return Wrap(
      spacing: Space.xs,
      runSpacing: 0,
      children: [
        for (final s in options)
          PillChip(
            key: ValueKey('duration-$s'),
            label: '$s s',
            icon: Icons.timer_outlined,
            selected: s == current,
            enabled: enabled,
            onTap: () => settings.benchmarkDuration = Duration(seconds: s),
          ),
      ],
    );
  }
}

/// Label + value row used in info cards ("Model", "EfficientDet-Lite0").
class InfoRow extends StatelessWidget {
  const InfoRow(
    this.label,
    this.value, {
    super.key,
    this.icon,
    this.valueWidget,
  });

  final String label;
  final String value;
  final IconData? icon;
  final Widget? valueWidget;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = BrandColors.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 18, color: c.inkSoft),
            const SizedBox(width: Space.xs),
          ],
          SizedBox(
            width: 104,
            child: Text(label, style: t.bodyMedium?.copyWith(color: c.inkSoft)),
          ),
          Expanded(
            child:
                valueWidget ??
                Text(
                  value,
                  style: t.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                ),
          ),
        ],
      ),
    );
  }
}

/// Translucent dark pill used over the camera preview.
class GlassPill extends StatelessWidget {
  const GlassPill({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
    this.tooltip,
  });

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsets padding;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final pill = DecoratedBox(
      decoration: BoxDecoration(
        color: Brand.ink.withValues(alpha: 0.55),
        borderRadius: Radii.all(Radii.pill),
        border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: Radii.all(Radii.pill),
          onTap: onTap,
          child: Padding(
            padding: padding,
            child: IconTheme(
              data: const IconThemeData(color: Colors.white, size: 20),
              child: DefaultTextStyle.merge(
                style: Theme.of(context).textTheme.labelLarge
                    ?.copyWith(color: Colors.white),
                child: child,
              ),
            ),
          ),
        ),
      ),
    );
    return tooltip == null ? pill : Tooltip(message: tooltip, child: pill);
  }
}
