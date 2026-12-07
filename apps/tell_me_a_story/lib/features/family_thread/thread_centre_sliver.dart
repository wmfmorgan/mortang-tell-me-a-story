import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import 'thread_center.dart';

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
  var _suppress = false;

  set focused(bool value) {
    if (_focused == value) return;
    final regained = value && !_focused;
    _focused = value;
    if (regained && _generation == _appliedGeneration) _suppress = true;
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
    final extent = box.size.height;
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
      _suppress = false;
      if (half == 0) return null;
      return half;
    }
    if (_suppress) {
      _appliedHalf = half;
      return null;
    }
    final delta = half - _appliedHalf;
    if (delta.abs() < threadPixelEpsilon) return null;
    _appliedHalf = half;
    return delta;
  }
}
