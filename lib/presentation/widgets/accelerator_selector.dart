import 'package:material_ui/material_ui.dart';

import '../../core/design/design.dart';
import '../../domain/accelerator.dart';

AcceleratorKind? kindOfChoice(AcceleratorChoice c) => switch (c) {
  AcceleratorChoice.auto => null,
  AcceleratorChoice.cpu => AcceleratorKind.cpu,
  AcceleratorChoice.gpu => AcceleratorKind.gpu,
  AcceleratorChoice.npu => AcceleratorKind.npu,
};

IconData acceleratorIcon(AcceleratorKind? k) => switch (k) {
  null => Icons.auto_awesome_rounded,
  AcceleratorKind.cpu => Icons.memory_rounded,
  AcceleratorKind.gpu => Icons.grid_view_rounded,
  AcceleratorKind.npu => Icons.bolt_rounded,
};

/// Auto / CPU / GPU / NPU as pill chips. Unavailable options are disabled
/// (key `accel-<name>`), with the reason as a tooltip and as a line below.
class AcceleratorSelector extends StatelessWidget {
  const AcceleratorSelector({
    super.key,
    required this.availability,
    required this.selected,
    required this.onChanged,
    this.isIOS = false,
  });

  final Map<AcceleratorKind, AcceleratorAvailability> availability;
  final AcceleratorChoice selected;

  /// Null disables the whole selector.
  final ValueChanged<AcceleratorChoice>? onChanged;
  final bool isIOS;

  AcceleratorAvailability? availabilityOf(AcceleratorChoice c) {
    final k = kindOfChoice(c);
    return k == null ? null : availability[k];
  }

  bool isEnabled(AcceleratorChoice c) =>
      onChanged != null && (availabilityOf(c)?.isAvailable ?? true);

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = BrandColors.of(context);
    final unavailable = [
      for (final k in AcceleratorKind.values)
        if (availability[k] case final a? when !a.isAvailable) a,
    ];
    final cb = onChanged;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: Space.xs,
          runSpacing: Space.xs,
          children: [
            for (final choice in AcceleratorChoice.values)
              _maybeTooltip(
                availabilityOf(choice)?.reason,
                PillChip(
                  key: ValueKey('accel-${choice.name}'),
                  label: choice.label,
                  icon: acceleratorIcon(kindOfChoice(choice)),
                  selected: choice == selected,
                  enabled: isEnabled(choice),
                  onTap: () => cb?.call(choice),
                ),
              ),
          ],
        ),
        for (final a in unavailable)
          Padding(
            padding: const EdgeInsets.only(top: Space.xs),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 1),
                  child: Icon(Icons.block_rounded, size: 15, color: c.inkSoft),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    '${a.kind.label(isIOS: isIOS)} unavailable: ${a.reason}',
                    style: t.bodySmall?.copyWith(
                      color: c.inkSoft,
                      height: 1.35,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _maybeTooltip(String? reason, Widget child) =>
      reason == null ? child : Tooltip(message: reason, child: child);
}
