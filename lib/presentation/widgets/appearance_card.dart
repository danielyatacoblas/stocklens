import 'package:material_ui/material_ui.dart';

import '../../app/app_state.dart';
import '../../core/design/design.dart';
import 'common.dart';

/// Settings > Appearance: follow the system, light or dark.
/// The choice is saved locally and the app cross-fades to the new theme.
class AppearanceCard extends StatelessWidget {
  const AppearanceCard({super.key});

  static const _options = [
    (ThemeMode.system, 'System', Icons.brightness_auto_rounded),
    (ThemeMode.light, 'Light', Icons.light_mode_rounded),
    (ThemeMode.dark, 'Dark', Icons.dark_mode_rounded),
  ];

  @override
  Widget build(BuildContext context) {
    final settings = AppScope.of(context).settings;
    final t = Theme.of(context).textTheme;
    return ListenableBuilder(
      listenable: settings,
      builder: (context, _) => SectionCard(
        title: 'Appearance',
        icon: Icons.palette_outlined,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: Space.xs,
              runSpacing: Space.xs,
              children: [
                for (final (mode, label, icon) in _options)
                  Semantics(
                    selected: settings.themeMode == mode,
                    button: true,
                    label: 'Theme: $label',
                    excludeSemantics: true,
                    child: PillChip(
                      key: ValueKey('theme-${mode.name}'),
                      label: label,
                      icon: icon,
                      selected: settings.themeMode == mode,
                      onTap: () => settings.themeMode = mode,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: Space.xs),
            Text(
              settings.themeMode == ThemeMode.system
                  ? 'Follows the phone setting. Saved on this device.'
                  : 'Saved on this device.',
              style: t.bodySmall?.copyWith(
                color: BrandColors.of(context).inkSoft,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
