import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Below this, a further correction would only relayout.
const _correctionFloor = 0.5;

/// Center sliver for the focused thread row.
///
/// An armed layout corrects by half the child's height. A later layout
/// corrects by the change in that half when the row grows or shrinks.
class ThreadCentreSliver extends SingleChildRenderObjectWidget {
  const ThreadCentreSliver({
    super.key,
    required this.generation,
    required this.focused,
    required Widget super.child,
  });

  /// Bumped by each re-anchor. A new value arms the next layout.
  final int generation;

  /// Corrections run only while this row holds focus.
  final bool focused;

  @override
  RenderObject createRenderObject(BuildContext context) {
    return _RenderThreadCentreSliver(generation, focused);
  }

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderThreadCentreSliver renderObject,
  ) {
    renderObject
      ..generation = generation
      ..focused = focused;
  }
}

class _RenderThreadCentreSliver extends RenderSliverSingleBoxAdapter {
  _RenderThreadCentreSliver(this._generation, this._focused);

  int _generation;
  int _appliedGeneration = -1;
  double _appliedHalf = 0;
  bool _focused;

  set focused(bool value) {
    if (_focused == value) return;
    _focused = value;
    markNeedsLayout();
  }

  set generation(int value) {
    if (_generation == value) return;
    _generation = value;
    markNeedsLayout();
  }

  @override
  void performLayout() {
    final box = child;
    if (box == null) {
      geometry = SliverGeometry.zero;
      return;
    }
    final constraints = this.constraints;
    box.layout(constraints.asBoxConstraints(), parentUsesSize: true);
    final extent = _mainExtent(box.size, constraints.axis);
    final correction = _takeCorrection(extent);
    if (correction != null) {
      geometry = SliverGeometry(scrollOffsetCorrection: correction);
      return;
    }
    final painted = calculatePaintOffset(constraints, from: 0, to: extent);
    final cache = calculateCacheOffset(constraints, from: 0, to: extent);
    geometry = SliverGeometry(
      scrollExtent: extent,
      paintExtent: painted,
      cacheExtent: cache,
      maxPaintExtent: extent,
      hitTestExtent: painted,
      hasVisualOverflow:
          extent > constraints.remainingPaintExtent ||
          constraints.scrollOffset > 0,
    );
    setChildParentData(box, constraints, geometry!);
  }

  double? _takeCorrection(double extent) {
    if (!_focused) return null;
    final half = extent / 2;
    if (_generation != _appliedGeneration) {
      _appliedGeneration = _generation;
      _appliedHalf = half;
      if (half == 0) return null;
      return half;
    }
    final delta = half - _appliedHalf;
    if (delta.abs() < _correctionFloor) return null;
    _appliedHalf = half;
    return delta;
  }
}

double _mainExtent(Size size, Axis axis) {
  return switch (axis) {
    Axis.horizontal => size.width,
    Axis.vertical => size.height,
  };
}
