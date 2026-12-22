import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/theme/album_theme.dart';
import '../../data/family_thread_density.dart';
import 'family_thread_copy.dart';

class DensityControl extends StatefulWidget {
  const DensityControl({
    super.key,
    required this.density,
    required this.onChanged,
    this.enabled = true,
  });

  final FamilyThreadDensity density;
  final ValueChanged<FamilyThreadDensity> onChanged;
  final bool enabled;

  @override
  State<DensityControl> createState() => _DensityControlState();
}

class _DensityControlState extends State<DensityControl>
    with SingleTickerProviderStateMixin {
  final _nodes = [for (final _ in FamilyThreadDensity.values) FocusNode()];
  final _keys = [for (final _ in FamilyThreadDensity.values) GlobalKey()];
  final _stackKey = GlobalKey();
  final _rects = List<Rect?>.filled(FamilyThreadDensity.values.length, null);
  late final AnimationController _slide;
  Rect? _from;
  Rect? _to;

  @override
  void initState() {
    super.initState();
    _slide = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 150),
    )..value = 1;
  }

  @override
  void dispose() {
    _slide.dispose();
    for (final node in _nodes) {
      node.dispose();
    }
    super.dispose();
  }

  @override
  void didUpdateWidget(DensityControl oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.density == widget.density) return;
    _from = _rects[oldWidget.density.index] ?? _to;
    _to = _rects[widget.density.index] ?? _to;
    final reduced = MediaQuery.disableAnimationsOf(context);
    if (reduced || _from == _to) {
      _slide.value = 1;
    } else {
      _slide.forward(from: 0);
    }
  }

  @override
  Widget build(BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback((_) => _measure());
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: FamilyThreadCopy.densityGroup,
      child: RadioGroup<FamilyThreadDensity>(
        groupValue: widget.density,
        onChanged: (value) {
          if (!widget.enabled || value == null) return;
          widget.onChanged(value);
        },
        child: LayoutBuilder(builder: _pill),
      ),
    );
  }

  Widget _pill(BuildContext context, BoxConstraints constraints) {
    final fill = constraints.hasTightWidth;
    return DecoratedBox(
      key: const Key('density-pill'),
      decoration: const ShapeDecoration(
        color: albumPillFill,
        shape: StadiumBorder(
          side: BorderSide(color: albumPillBorder, width: 1),
        ),
      ),
      child: SizedBox(
        height: 44,
        width: fill ? constraints.maxWidth : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Stack(
            key: _stackKey,
            clipBehavior: Clip.none,
            children: [if (_to != null) _thumb(), _stops(context, fill)],
          ),
        ),
      ),
    );
  }

  Widget _thumb() {
    return AnimatedBuilder(
      animation: _slide,
      builder: (context, child) {
        final t = Curves.easeOut.transform(_slide.value);
        final rect = Rect.lerp(_from ?? _to, _to, t)!;
        return Positioned(
          left: rect.left,
          top: rect.top,
          width: rect.width,
          height: rect.height,
          child: child!,
        );
      },
      child: DecoratedBox(
        key: const Key('density-pill-thumb'),
        decoration: ShapeDecoration(
          color: widget.enabled ? albumTerracotta : albumPillBorder,
          shape: const StadiumBorder(),
        ),
      ),
    );
  }

  Widget _stops(BuildContext context, bool fill) {
    return Row(
      mainAxisSize: fill ? MainAxisSize.max : MainAxisSize.min,
      children: [
        for (final stop in FamilyThreadDensity.values)
          fill
              ? Expanded(child: _stop(context, stop, fill))
              : _stop(context, stop, fill),
      ],
    );
  }

  Widget _stop(BuildContext context, FamilyThreadDensity stop, bool fill) {
    final name = FamilyThreadCopy.stopName(stop);
    return RawRadio<FamilyThreadDensity>(
      value: stop,
      enabled: widget.enabled,
      toggleable: false,
      autofocus: false,
      focusNode: _nodes[stop.index],
      mouseCursor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.disabled)
            ? SystemMouseCursors.basic
            : SystemMouseCursors.click,
      ),
      groupRegistry: RadioGroup.maybeOf<FamilyThreadDensity>(context),
      builder: (context, state) => _StopFace(
        name: name,
        selected: widget.density == stop,
        enabled: widget.enabled,
        fill: fill,
        segmentKey: _keys[stop.index],
        state: state,
      ),
    );
  }

  void _measure() {
    if (!mounted) return;
    final stack = _stackKey.currentContext?.findRenderObject() as RenderBox?;
    if (stack == null || !stack.hasSize) return;
    for (var i = 0; i < _keys.length; i++) {
      final box = _keys[i].currentContext?.findRenderObject() as RenderBox?;
      if (box == null || !box.hasSize) return;
      _rects[i] = box.localToGlobal(Offset.zero, ancestor: stack) & box.size;
    }
    final next = _rects[widget.density.index];
    if (next == null || _to == next) return;
    setState(() {
      _from ??= next;
      _to = next;
    });
    if (!_slide.isAnimating) _slide.value = 1;
  }
}

class _StopFace extends StatelessWidget {
  const _StopFace({
    required this.name,
    required this.selected,
    required this.enabled,
    required this.fill,
    required this.segmentKey,
    required this.state,
  });

  final String name;
  final bool selected;
  final bool enabled;
  final bool fill;
  final GlobalKey segmentKey;
  final ToggleableStateMixin state;

  @override
  Widget build(BuildContext context) {
    final hover =
        !selected &&
        enabled &&
        (state.states.contains(WidgetState.hovered) ||
            state.states.contains(WidgetState.pressed));
    return SizedBox(
      key: Key('density-stop-$name'),
      height: 44,
      width: fill ? double.infinity : null,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          if (enabled && state.states.contains(WidgetState.focused))
            const Positioned(
              left: -4,
              right: -4,
              top: 0,
              bottom: 0,
              child: IgnorePointer(
                child: DecoratedBox(
                  key: Key('density-focus-ring'),
                  decoration: ShapeDecoration(
                    shape: StadiumBorder(
                      side: BorderSide(color: albumTerracotta, width: 2),
                    ),
                  ),
                ),
              ),
            ),
          ConstrainedBox(
            key: segmentKey,
            constraints: const BoxConstraints(minWidth: 72, minHeight: 36),
            child: SizedBox(
              key: Key('density-segment-$name'),
              height: 36,
              width: fill ? double.infinity : null,
              child: DecoratedBox(
                decoration: ShapeDecoration(
                  color: hover ? albumPaleRose : albumBackdropClear,
                  shape: const StadiumBorder(),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        name,
                        maxLines: 1,
                        style: GoogleFonts.sourceSans3(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: !enabled
                              ? albumInkDim
                              : selected
                              ? albumWhite
                              : albumInk,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
