import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Eases a row from [from] to the child's height while [animation] runs.
///
/// A null [from] is the resting size: the child keeps its natural height.
/// A stopped controller holds the in-between height because [animation] does.
class ThreadSettleSize extends SingleChildRenderObjectWidget {
  const ThreadSettleSize({
    super.key,
    required this.animation,
    required this.from,
    required super.child,
  });

  final Animation<double> animation;

  /// Height the row had when this settle started. Null passes the child through.
  final double? from;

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
  double? _from;

  set animation(Animation<double> value) {
    if (identical(_animation, value)) return;
    _animation.removeListener(_tick);
    _animation = value;
    _animation.addListener(_tick);
  }

  void _tick() {
    if (_from != null) markNeedsLayout();
  }

  set from(double? value) {
    if (_from == value) return;
    _from = value;
    markNeedsLayout();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _animation.addListener(_tick);
  }

  @override
  void detach() {
    _animation.removeListener(_tick);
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
    final from = _from;
    final t = _animation.value;
    if (from == null || t >= 1) return natural;
    return from + (natural - from) * t;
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
