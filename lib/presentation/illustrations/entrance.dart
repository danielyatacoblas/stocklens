import 'package:material_ui/material_ui.dart';

import '../../core/design/tokens.dart';

/// One-shot fade + slide-up entrance. Give items in a list increasing
/// [index] values for a cheap stagger; key it by the item so only new items
/// animate when the list changes.
class FadeSlideIn extends StatelessWidget {
  const FadeSlideIn({
    super.key,
    required this.child,
    this.index = 0,
    this.offset = 16,
  });

  final Widget child;
  final int index;

  /// Vertical travel in logical pixels.
  final double offset;

  @override
  Widget build(BuildContext context) {
    final step = index.clamp(0, 8) * 60;
    final total = Motion.slow.inMilliseconds + step;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: total),
      curve: Interval(step / total, 1, curve: Motion.curve),
      child: child,
      builder: (context, v, child) => Opacity(
        opacity: v,
        child: Transform.translate(
          offset: Offset(0, offset * (1 - v)),
          child: child,
        ),
      ),
    );
  }
}
