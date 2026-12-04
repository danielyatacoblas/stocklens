import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

/// Minimum tap target on Android and iOS (Material guideline: 48 x 48 dp).
const minTapTarget = Size(48, 48);

/// How much the user's text size setting grows body text (1 = default).
/// Fixed-size boxes that hold text multiply their size by this.
double textGrowth(BuildContext context) =>
    math.max(1, MediaQuery.textScalerOf(context).scale(16) / 16);

/// WCAG 2.x contrast ratio between two opaque colors.
double contrastRatio(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

/// [fg] nudged toward black or white (away from [bg]) until it reaches
/// [min] contrast on [bg]. Returns [fg] unchanged when it already passes,
/// and the closest it can get when it cannot.
Color readableOn(Color fg, Color bg, {double min = 4.5}) {
  if (contrastRatio(fg, bg) >= min) return fg;
  final target = fg.computeLuminance() >= bg.computeLuminance()
      ? Colors.white
      : Colors.black;
  var best = fg;
  for (var t = 0.05; t <= 1.0001; t += 0.05) {
    best = Color.lerp(fg, target, t)!;
    if (contrastRatio(best, bg) >= min) return best;
  }
  return best;
}

/// Gives [child] a tap target of at least [minSize] without changing how it
/// looks: the extra room is empty, and taps that land in it are sent to the
/// child's center (same idea as Material's padded tap target size).
class TapTarget extends SingleChildRenderObjectWidget {
  const TapTarget({super.key, this.minSize = minTapTarget, super.child});

  final Size minSize;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      RenderTapTarget(minSize);

  @override
  void updateRenderObject(BuildContext context, RenderTapTarget renderObject) {
    renderObject.minSize = minSize;
  }
}

/// Render object behind [TapTarget].
class RenderTapTarget extends RenderShiftedBox {
  RenderTapTarget(this._minSize) : super(null);

  Size _minSize;
  Size get minSize => _minSize;
  set minSize(Size value) {
    if (_minSize == value) return;
    _minSize = value;
    markNeedsLayout();
  }

  Size _sized(Size childSize) => Size(
    math.max(childSize.width, minSize.width),
    math.max(childSize.height, minSize.height),
  );

  @override
  double computeMinIntrinsicWidth(double height) =>
      math.max(child?.getMinIntrinsicWidth(height) ?? 0, minSize.width);

  @override
  double computeMaxIntrinsicWidth(double height) =>
      math.max(child?.getMaxIntrinsicWidth(height) ?? 0, minSize.width);

  @override
  double computeMinIntrinsicHeight(double width) =>
      math.max(child?.getMinIntrinsicHeight(width) ?? 0, minSize.height);

  @override
  double computeMaxIntrinsicHeight(double width) =>
      math.max(child?.getMaxIntrinsicHeight(width) ?? 0, minSize.height);

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final c = child;
    if (c == null) return constraints.constrain(minSize);
    return constraints.constrain(_sized(c.getDryLayout(constraints)));
  }

  @override
  void performLayout() {
    final c = child;
    if (c == null) {
      size = constraints.constrain(minSize);
      return;
    }
    c.layout(constraints, parentUsesSize: true);
    size = constraints.constrain(_sized(c.size));
    (c.parentData! as BoxParentData).offset = Alignment.center.alongOffset(
      size - c.size as Offset,
    );
  }

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (super.hitTest(result, position: position)) return true;
    final c = child;
    if (c == null || !size.contains(position)) return false;
    final center = c.size.center(Offset.zero);
    return result.addWithRawTransform(
      transform: MatrixUtils.forceToPoint(center),
      position: center,
      hitTest: (result, position) => c.hitTest(result, position: center),
    );
  }
}
