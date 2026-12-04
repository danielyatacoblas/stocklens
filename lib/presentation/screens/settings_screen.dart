import 'package:material_ui/material_ui.dart';

import '../../app/app.dart';
import '../../app/app_state.dart';
import '../../app/theme.dart';
import '../../core/design/design.dart';
import '../../domain/accelerator.dart';
import '../format.dart';
import '../widgets/accelerator_selector.dart';
import '../widgets/appearance_card.dart';
import '../widgets/common.dart';

/// COCO labels that make sense on a store shelf.
const shelfLabels = [
  'bottle',
  'cup',
  'wine glass',
  'bowl',
  'banana',
  'apple',
  'orange',
  'book',
  'vase',
];

/// Settings tab (inside the shell: no back button).
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final s = state.settings;
    return Scaffold(
      body: ListenableBuilder(
        listenable: Listenable.merge([s, state.scans]),
        builder: (context, _) => SingleChildScrollView(
          padding: const EdgeInsets.only(bottom: Space.xxl),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const BrandHeader(
                eyebrow: 'StockLens',
                title: 'Settings',
                subtitle: 'Everything runs on this phone.',
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  Space.md,
                  Space.lg,
                  Space.md,
                  0,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const AppearanceCard(),
                    const SizedBox(height: Space.md),
                    _scanning(context, state),
                    const SizedBox(height: Space.md),
                    SectionCard(
                      title: 'Benchmark',
                      icon: Icons.speed_rounded,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _label(context, 'Duration per accelerator'),
                          DurationSelector(settings: s),
                        ],
                      ),
                    ),
                    const SizedBox(height: Space.md),
                    _device(context, state),
                    const SizedBox(height: Space.md),
                    _data(context, state),
                    const SizedBox(height: Space.md),
                    _more(context),
                    const SizedBox(height: Space.md),
                    Text(
                      'Settings live in memory only. Nothing is stored or sent.',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodySmall
                          ?.copyWith(color: BrandColors.of(context).inkSoft),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _label(BuildContext context, String text, {String? value}) => Padding(
    padding: const EdgeInsets.only(bottom: Space.xs),
    child: Row(
      children: [
        Expanded(
          child: Text(text, style: Theme.of(context).textTheme.labelLarge),
        ),
        if (value != null)
          Text(
            value,
            style: Theme.of(context).textTheme.labelLarge
                ?.copyWith(color: Theme.of(context).colorScheme.primary),
          ),
      ],
    ),
  );

  Widget _scanning(BuildContext context, AppState state) {
    final s = state.settings;
    final t = Theme.of(context).textTheme;
    final c = BrandColors.of(context);
    return SectionCard(
      title: 'Scanning',
      icon: Icons.center_focus_strong_rounded,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _label(context, 'Accelerator'),
          AcceleratorSelector(
            availability: state.availability,
            selected: s.accelerator,
            isIOS: state.isIOS,
            onChanged: (v) => s.accelerator = v,
          ),
          const SizedBox(height: Space.lg),
          _label(context, 'Camera resolution'),
          Wrap(
            spacing: Space.xs,
            runSpacing: Space.xs,
            children: [
              for (final (v, l) in const [
                ('low', 'Low'),
                ('medium', 'Medium'),
                ('high', 'High'),
              ])
                PillChip(
                  key: ValueKey('resolution-$v'),
                  label: l,
                  selected: s.resolution == v,
                  onTap: () => s.resolution = v,
                ),
            ],
          ),
          const SizedBox(height: Space.lg),
          _label(
            context,
            'Confidence threshold',
            value: '${(s.minScore * 100).round()}%',
          ),
          SliderTheme(
            data: SliderTheme.of(context)
                .copyWith(thumbColor: c.accent, trackHeight: 6),
            child: Slider(
              key: const ValueKey('settings-confidence'),
              value: s.minScore,
              min: 0.05,
              max: 0.95,
              divisions: 18,
              label: '${(s.minScore * 100).round()}%',
              onChanged: (v) => s.minScore = v,
            ),
          ),
          Text(
            'Higher = fewer false boxes, but faint products may be missed.',
            style: t.bodySmall?.copyWith(color: c.inkSoft),
          ),
          const SizedBox(height: Space.lg),
          _label(context, 'Products to count'),
          Wrap(
            spacing: Space.xs,
            runSpacing: Space.xs,
            children: [
              for (final l in shelfLabels)
                PillChip(
                  key: ValueKey('class-$l'),
                  label: productName(l),
                  selected: s.countClasses.contains(l),
                  onTap: () => s.toggleClass(l),
                ),
            ],
          ),
          const SizedBox(height: Space.xs),
          Text(
            s.countClasses.isEmpty
                ? 'None selected: every detected product is counted.'
                : 'Counting ${s.countClasses.length} product types.',
            style: t.bodySmall?.copyWith(color: c.inkSoft),
          ),
        ],
      ),
    );
  }

  Widget _device(BuildContext context, AppState state) {
    final theme = Theme.of(context);
    final t = theme.textTheme;
    final c = BrandColors.of(context);
    final d = state.device;
    return SectionCard(
      title: 'Device',
      icon: Icons.smartphone_rounded,
      child: d == null
          ? Text(
              'Reading device…',
              style: t.bodyMedium?.copyWith(color: c.inkSoft),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                InfoRow(
                  'Model',
                  d.displayName.isEmpty ? d.model : d.displayName,
                ),
                InfoRow('SoC', d.soc.isEmpty ? 'unknown' : d.soc),
                InfoRow('OS', osLabel(d)),
                const SizedBox(height: Space.xs),
                Divider(color: c.line),
                const SizedBox(height: Space.xs),
                for (final k in AcceleratorKind.values)
                  if (state.availability[k] case final a?)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          IconBadge(
                            acceleratorIcon(k),
                            color: acceleratorColor(k.index, theme.brightness),
                            size: 32,
                          ),
                          const SizedBox(width: Space.sm),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  k.label(isIOS: state.isIOS),
                                  style: t.titleSmall,
                                ),
                                if (a.reason != null)
                                  Text(
                                    a.reason!,
                                    style: t.bodySmall?.copyWith(
                                      color: c.inkSoft,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          const SizedBox(width: Space.xs),
                          a.isAvailable
                              ? Tag('✓ Ready', color: c.success)
                              : Tag('✗ Off', color: c.danger),
                        ],
                      ),
                    ),
              ],
            ),
    );
  }

  Widget _data(BuildContext context, AppState state) {
    final t = Theme.of(context).textTheme;
    final c = BrandColors.of(context);
    final has = state.scans.hasSampleData;
    return SectionCard(
      title: 'Data',
      icon: Icons.inventory_2_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            has
                ? 'Sample data: the history starts with example scans of a minimarket so you can explore. '
                      'Clear them before counting your own shelves.'
                : 'Sample data cleared. Only your own scans are shown.',
            style: t.bodySmall?.copyWith(color: c.inkSoft, height: 1.4),
          ),
          if (has) ...[
            const SizedBox(height: Space.sm),
            OutlinedButton.icon(
              key: const ValueKey('settings-clear-samples'),
              onPressed: state.scans.clearSamples,
              icon: Icon(Icons.delete_sweep_outlined, color: c.danger),
              label: Text(
                'Clear sample data',
                style: TextStyle(color: c.danger),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _more(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = BrandColors.of(context);
    Widget row(
      Key key,
      IconData icon,
      String title,
      String subtitle,
      String route,
    ) => InkWell(
      key: key,
      borderRadius: Radii.all(Radii.sm),
      onTap: () => Navigator.of(context).pushNamed(route),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: Space.xs),
        child: Row(
          children: [
            IconBadge(icon, size: 36),
            const SizedBox(width: Space.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: t.titleSmall),
                  Text(
                    subtitle,
                    style: t.bodySmall?.copyWith(color: c.inkSoft),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: c.inkSoft),
          ],
        ),
      ),
    );
    return AppCard(
      padding: const EdgeInsets.symmetric(
        horizontal: Space.md,
        vertical: Space.xs,
      ),
      child: Column(
        children: [
          row(
            const ValueKey('settings-intro'),
            Icons.slideshow_rounded,
            'Show intro again',
            'The quick tour of the app',
            Routes.onboarding,
          ),
          Divider(color: c.line),
          row(
            const ValueKey('settings-about'),
            Icons.info_outline_rounded,
            'About StockLens',
            'Privacy, model, licenses',
            Routes.about,
          ),
        ],
      ),
    );
  }
}
