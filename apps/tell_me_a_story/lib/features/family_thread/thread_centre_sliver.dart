import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import 'thread_center.dart';

/// Center sliver for the focused thread row.
///
/// An armed layout corrects by half the child's height. A later layout
/// corrects by the change in that half when the row grows or shrinks.
/// Skips [scrollOffsetCorrection] when [SliverConstraints.remainingCacheExtent]
/// is zero so the viewport cannot repeat a delta while the child stays off-screen.
class ThreadCentreSliver extends SingleChildRenderObjectWidget {
  const ThreadCentreSliver({
    super.key,
    required this.generation,
    required this.focused,
    required this.deltas,
    required this.alignOversizeTop,
    required Widget super.child,
  });

  /// Bumped by each re-anchor. A new value arms the next layout.
  final int generation;

  /// Corrections run only while this row holds focus.
  final bool focused;

  final bool deltas;

  /// When true, a row taller than the viewport top-aligns instead of centring.
  final bool alignOversizeTop;

  @override
  RenderObject createRenderObject(BuildContext context) {
    return _RenderThreadCentreSliver(
      generation,
      focused,
      deltas,
      alignOversizeTop,
    );
  }

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderThreadCentreSliver renderObject,
  ) {
    renderObject
      ..generation = generation
      ..focused = focused
      ..deltas = deltas
      ..alignOversizeTop = alignOversizeTop;
  }
}

class _RenderThreadCentreSliver extends RenderSliverSingleBoxAdapter {
  _RenderThreadCentreSliver(
    this._generation,
    this._focused,
    this._deltas,
    this._alignOversizeTop,
  );

  int _generation;
  int _appliedGeneration = -1;
  double _appliedOffset = 0;
  bool _focused;
  bool _deltas;
  bool _alignOversizeTop;
  var _suppress = false;

  set alignOversizeTop(bool value) {
    if (_alignOversizeTop == value) return;
    _alignOversizeTop = value;
    markNeedsLayout();
  }

  set deltas(bool value) {
    if (_deltas == value) return;
    _deltas = value;
    markNeedsLayout();
  }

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
    final viewport = constraints.viewportMainAxisExtent;
    final correction = _takeCorrection(extent, viewport);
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

  double? _takeCorrection(double extent, double viewport) {
    if (!_focused) return null;
    final target = _scrollCorrection(extent, viewport, _alignOversizeTop);
    final laysOutAgain = constraints.remainingCacheExtent > 0;
    if (_generation != _appliedGeneration) {
      _appliedGeneration = _generation;
      _appliedOffset = target;
      _suppress = false;
      if (target == 0) return null;
      if (!laysOutAgain) return null;
      return target;
    }
    if (_suppress || !_deltas) {
      _appliedOffset = target;
      return null;
    }
    final delta = target - _appliedOffset;
    if (delta.abs() < threadPixelEpsilon) return null;
    _appliedOffset = target;
    if (!laysOutAgain) return null;
    return delta;
  }

  /// Centres short rows; lifts tall rows so the top stays in the viewport.
  static double _scrollCorrection(
    double extent,
    double viewport,
    bool alignOversizeTop,
  ) {
    if (!alignOversizeTop) return extent / 2;
    return math.min(extent, viewport) / 2;
  }
}
