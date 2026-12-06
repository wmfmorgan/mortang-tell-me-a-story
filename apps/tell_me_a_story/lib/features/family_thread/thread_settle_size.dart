import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Eases a row from [from] to the child's height while [animation] runs.
///
/// A stopped controller keeps the in-between height until it runs again.
class ThreadSettleSize extends SingleChildRenderObjectWidget {
  const ThreadSettleSize({
    super.key,
    required this.animation,
    required this.from,
    required super.child,
  });

  final Animation<double> animation;

  /// Height the row had when this settle started.
  final double from;

  @override
  RenderObject createRenderObject(BuildContext context) {
    return _RenderThreadSettleSize(animation, from);
  }

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderThreadSettleSize renderObject,
  ) {
    renderObject
      ..animation = animation
      ..from = from;
  }
}

class _RenderThreadSettleSize extends RenderProxyBox {
  _RenderThreadSettleSize(this._animation, this._from);

  Animation<double> _animation;
  double _from;
  double? _frozen;

  set animation(Animation<double> value) {
    if (identical(_animation, value)) return;
    _animation.removeListener(markNeedsLayout);
    _animation = value;
    _animation.addListener(markNeedsLayout);
  }

  set from(double value) {
    if (_from == value) return;
    _from = value;
    _frozen = null;
    markNeedsLayout();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _animation.addListener(markNeedsLayout);
  }

  @override
  void detach() {
    _animation.removeListener(markNeedsLayout);
    super.detach();
  }

  @override
  void performLayout() {
    final box = child;
    if (box == null) {
      size = constraints.smallest;
      return;
    }
    box.layout(constraints, parentUsesSize: true);
    size = Size(box.size.width, _height(box.size.height));
  }

  double _height(double natural) {
    final t = _animation.value;
    if (_animation.isAnimating) {
      _frozen = null;
      return _from + (natural - _from) * t;
    }
    if (t >= 1) return natural;
    return _frozen ??= _from + (natural - _from) * t;
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    context.pushClipRect(needsCompositing, offset, Offset.zero & size, (
      PaintingContext ctx,
      Offset off,
    ) {
      super.paint(ctx, off);
    });
  }
}
