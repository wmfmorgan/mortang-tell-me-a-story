import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/theme/album_theme.dart';
import 'thread_row_metrics.dart';

/// Lays the child out at [width] and reports that height.
///
/// A plain [SizedBox] measures text at the row width, then wraps it narrower.
class CardSlot extends SingleChildRenderObjectWidget {
  const CardSlot({super.key, required this.width, required super.child});

  final double width;

  @override
  RenderObject createRenderObject(BuildContext context) {
    return _RenderCardSlot(width);
  }

  @override
  void updateRenderObject(BuildContext context, _RenderCardSlot renderObject) {
    renderObject.width = width;
  }
}

class _RenderCardSlot extends RenderProxyBox {
  _RenderCardSlot(this._width);

  double _width;

  set width(double value) {
    if (_width == value) return;
    _width = value;
    markNeedsLayout();
  }

  @override
  double computeMinIntrinsicHeight(double width) => _heightAt(width);

  @override
  double computeMaxIntrinsicHeight(double width) => _heightAt(width);

  double _heightAt(double width) {
    final box = child;
    if (box == null) return 0;
    return box.getMaxIntrinsicHeight(math.min(width, _width));
  }

  @override
  void performLayout() {
    final box = child;
    final laid = math.min(_width, constraints.maxWidth);
    if (box == null) {
      size = constraints.constrain(Size(laid, 0));
      return;
    }
    box.layout(BoxConstraints.tightFor(width: laid), parentUsesSize: true);
    size = constraints.constrain(Size(box.size.width, box.size.height));
  }
}

double cardWidth(
  double column, {
  required double max,
  required bool singleSide,
}) {
  final width = math.max(0.0, column);
  if (singleSide || width <= max) return width;
  return max;
}

TextStyle cardPhotoCountStyle() {
  return GoogleFonts.sourceSans3(fontSize: threadChipLabel, color: albumInkDim);
}

const cardDivider = ColoredBox(
  color: albumPillBorder,
  child: SizedBox(height: threadDivider),
);
