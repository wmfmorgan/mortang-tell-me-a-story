import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/theme/album_theme.dart';
import '../../data/stories_api.dart';
import 'family_thread_copy.dart';
import 'thread_filter.dart';
import 'time_scrubber_model.dart';

class TimeScrubber extends StatefulWidget {
  const TimeScrubber({
    super.key,
    required this.stories,
    required this.focusStoryId,
    required this.vertical,
    required this.onPreview,
    required this.onCommit,
    this.filter = ThreadFilter.cleared,
    this.loading = false,
  });

  final List<Story> stories;
  final ThreadFilter filter;
  final String? focusStoryId;
  final bool vertical;
  final ValueChanged<String?> onPreview;
  final ValueChanged<String> onCommit;
  final bool loading;

  @override
  State<TimeScrubber> createState() => _TimeScrubberState();
}

class _TimeScrubberState extends State<TimeScrubber>
    with SingleTickerProviderStateMixin {
  final _focus = FocusNode(debugLabel: 'time-scrubber');
  String? _dragId;
  String? _selfId;
  late final AnimationController _chip;
  var _fromIndex = 0.0;
  var _toIndex = 0.0;
  Curve _chipCurve = Curves.easeInOutCubic;
  var _dialPhase = _DialPhase.idle;
  var _dialPitch = 1.0;
  var _reduceMotion = false;
  int? _lastDetent;
  String? _pendingCommitId;
  var _caughtMidMotion = false;
  var _dialTapConsumed = false;
  Timer? _wheelTimer;
  var _wheelGeneration = 0;

  // An accepted pan reports pointer cancel as onPanEnd, not onPanCancel.
  var _pointerCancelled = false;

  TimeScrubberModel get _model =>
      TimeScrubberModel.build(widget.stories, widget.filter);

  double get _chipIndex {
    final t = _chipCurve.transform(_chip.value);
    return _fromIndex + (_toIndex - _fromIndex) * t;
  }

  @override
  void initState() {
    super.initState();
    _chip = AnimationController(vsync: this, duration: _tapDuration)..value = 1;
    _chip.addListener(_onChipTick);
    _chip.addStatusListener(_onChipStatus);
    _snapChip(_showingIndex(_model));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.disableAnimationsOf(context);
  }

  @override
  void didUpdateWidget(TimeScrubber oldWidget) {
    super.didUpdateWidget(oldWidget);
    final model = _model;
    if (widget.loading || model.isEmpty) return;
    final next = _showingIndex(model);
    if (_dialPhase != _DialPhase.idle) return;
    if (_dragId != null) {
      _snapChip(next);
      return;
    }
    if (_selfId != null && widget.focusStoryId == _selfId) {
      _selfId = null;
      return;
    }
    _selfId = null;
    final oldModel = TimeScrubberModel.build(
      oldWidget.stories,
      oldWidget.filter,
    );
    if (oldWidget.loading || oldModel.isEmpty) {
      _snapChip(next);
      return;
    }
    final previous = oldModel.showingDecade(oldWidget.focusStoryId);
    if (model.showingDecade(widget.focusStoryId) == previous) {
      final slot = model.slotOf(previous).toDouble();
      if ((slot - _toIndex).abs() >= 0.001) _snapChip(slot);
      return;
    }
    _moveChip(next, _followDuration, Curves.easeOut);
  }

  @override
  void dispose() {
    _wheelTimer?.cancel();
    final preview = widget.onPreview;
    final pending = _dragId != null;
    _dragId = null;
    _chip.dispose();
    _focus.dispose();
    super.dispose();
    if (!pending) return;
    WidgetsBinding.instance.addPostFrameCallback((_) => preview(null));
  }

  @override
  Widget build(BuildContext context) {
    if (widget.loading) return _EmptyDialPill(vertical: widget.vertical);
    final model = _model;
    if (model.isEmpty) return const SizedBox.shrink();
    return _live(model);
  }

  Widget _live(TimeScrubberModel model) {
    final showing = model.showingDecade(widget.focusStoryId);
    return AnimatedBuilder(
      animation: _chip,
      builder: (context, _) {
        return Semantics(
          container: true,
          slider: true,
          label: FamilyThreadCopy.scrubberSlider(
            oldest: model.decadeAt(0),
            newest: model.decadeAt(model.tickCount - 1),
            showing: showing,
          ),
          value: FamilyThreadCopy.scrubberTick(showing),
          increasedValue: _stepTick(model, 1, showing),
          decreasedValue: _stepTick(model, -1, showing),
          onIncrease: () => _commitStep(1),
          onDecrease: () => _commitStep(-1),
          child: Focus(
            focusNode: _focus,
            onKeyEvent: _onKey,
            child: Listener(
              onPointerDown: (_) {
                _dialTapConsumed = false;
                _pointerCancelled = false;
                _focus.requestFocus();
                _catchDial();
              },
              child: _track(model, showing),
            ),
          ),
        );
      },
    );
  }

  Widget _track(TimeScrubberModel model, int showing) {
    if (widget.vertical) {
      return _DialTrack(
        model: model,
        chipIndex: _chipIndex,
        focus: _focus,
        dragging: _dialPhase == _DialPhase.dragging,
        onDialTapUp: _dialTapUp,
        onCatchPointerUp: _onDialPointerUp,
        onDialStart: _dialPanStart,
        onDialUpdate: _dialPanUpdate,
        onDialEnd: _dialPanEnd,
        onCancel: _dialCancel,
        onPointerCancel: () => _pointerCancelled = true,
        onPointerSignal: _onDialPointerSignal,
      );
    }
    return _CentredDialTrack(
      model: model,
      chipIndex: _chipIndex,
      axis: Axis.horizontal,
      pitch: _phonePitch,
      chipWidth: _phoneChipWidth,
      focus: _focus,
      onDialTapUp: _dialTapUp,
      onCatchPointerUp: _onDialPointerUp,
      onDialStart: _dialPanStart,
      onDialDelta: _centredPanDelta,
      onDialEnd: _dialPanEnd,
      onCancel: _dialCancel,
      onPointerCancel: () => _pointerCancelled = true,
    );
  }

  void _centredPanDelta(double dx) {
    _dialPanUpdate(_model.clampEligibleIndex(_chipIndex - dx / _phonePitch));
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    if (!node.hasPrimaryFocus) return KeyEventResult.ignored;
    final delta = TimeScrubberModel.keyDelta(event.logicalKey);
    if (delta == null) return KeyEventResult.ignored;
    _cancelWheelTimer();
    _commitStep(delta);
    return KeyEventResult.handled;
  }

  void _commitStep(int delta) {
    final id = _model.stepId(_selfId ?? widget.focusStoryId, delta);
    if (id != null) _commitTo(id);
  }

  void _tap(double t) {
    _cancelWheelTimer();
    if (_dialPhase != _DialPhase.idle) {
      _chip.stop();
      _pendingCommitId = null;
      _dragId = null;
      _lastDetent = null;
      _dialPhase = _DialPhase.idle;
      setState(() {});
    }
    final id = _model.tapPick(t, widget.focusStoryId)?.id;
    if (id != null) _commitTo(id);
  }

  void _commitTo(String id) {
    _cancelWheelTimer();
    _pendingCommitId = null;
    _caughtMidMotion = false;
    _dragId = null;
    _lastDetent = null;
    _dialPhase = _DialPhase.idle;
    final model = _model;
    _moveChip(
      model.slotOf(model.showingDecade(id)).toDouble(),
      _tapDuration,
      Curves.easeInOutCubic,
    );
    _selfId = id;
    widget.onCommit(id);
    setState(() {});
  }

  void _moveChip(double target, Duration duration, Curve curve) {
    final current = _chipIndex;
    _fromIndex = current;
    _toIndex = target;
    _chipCurve = curve;
    final cut = _reduceMotion || (current - target).abs() < 0.001;
    if (cut) {
      _snapChip(target);
      return;
    }
    _chip.duration = duration;
    _chip.forward(from: 0);
  }

  void _snapChip(double target) {
    _chip.stop();
    _fromIndex = target;
    _toIndex = target;
    _chip.value = 1;
  }

  String _stepTick(TimeScrubberModel model, int delta, int showing) {
    final id = model.stepId(widget.focusStoryId, delta);
    if (id == null) return FamilyThreadCopy.scrubberTick(showing);
    return FamilyThreadCopy.scrubberTick(model.showingDecade(id));
  }

  double _showingIndex(TimeScrubberModel model) {
    if (model.isEmpty) return 0;
    return model.slotOf(model.showingDecade(widget.focusStoryId)).toDouble();
  }

  void _drag(double t) {
    final id = _model.dragPick(t)?.id;
    if (id == null) return;
    _dragId = id;
    widget.onPreview(id);
  }

  void _finishDrag() {
    final id = _dragId;
    final cancelled = _pointerCancelled;
    _dragId = null;
    _pointerCancelled = false;
    if (cancelled) {
      widget.onPreview(null);
      return;
    }
    if (id != null) widget.onCommit(id);
  }

  void _cancelDrag() {
    _pointerCancelled = false;
    if (_dragId == null) return;
    _dragId = null;
    widget.onPreview(null);
  }

  void _onDialPointerUp() {
    if (_caughtMidMotion) {
      _catchTapRelease();
    }
  }

  void _catchDial() {
    _cancelWheelTimer();
    if (_model.firstEligibleIndex == _model.lastEligibleIndex) return;
    if (_dialPhase == _DialPhase.idle && !_chip.isAnimating) return;
    final held = _chipIndex;
    _chip.stop();
    _pendingCommitId = null;
    _dialPhase = _DialPhase.dragging;
    _caughtMidMotion = true;
    _snapChip(held);
    setState(() {});
  }

  void _dialTapUp(double t) {
    if (_dialTapConsumed) {
      _dialTapConsumed = false;
      return;
    }
    if (_dialPhase == _DialPhase.gliding ||
        (_dialPhase == _DialPhase.idle && _chip.isAnimating)) {
      _catchDial();
    }
    if (_caughtMidMotion) {
      _catchTapRelease();
      return;
    }
    _tap(t);
  }

  void _catchTapRelease() {
    if (!_caughtMidMotion) return;
    _caughtMidMotion = false;
    _dialTapConsumed = true;
    _chip.stop();
    final held = _chipIndex;
    _snapChip(held);
    _dialPhase = _DialPhase.dragging;
    final model = _model;
    final snap = model.snapEligibleIndex(
      held,
      velocityDyPtPerSec: 0,
      pitch: _dialPitch,
    );
    _pendingCommitId = model.previewStoryAtIndex(snap.toDouble())?.id;
    _snapChip(snap.toDouble());
    _settleDial();
  }

  void _dialPanStart(double index, double pitch) {
    _cancelWheelTimer();
    final model = _model;
    if (model.firstEligibleIndex == model.lastEligibleIndex) return;
    if (_dialPhase == _DialPhase.gliding ||
        (_dialPhase == _DialPhase.idle && _chip.isAnimating)) {
      _catchDial();
    }
    final catchMotion = _dialPhase != _DialPhase.idle || _chip.isAnimating;
    final held = _chipIndex;
    _chip.stop();
    _pendingCommitId = null;
    _dialPitch = pitch;
    _dialPhase = _DialPhase.dragging;
    _lastDetent = catchMotion
        ? model.nearestEligibleIndex(held.round().clamp(0, model.tickCount - 1))
        : model.nearestEligibleIndex(
            _showingIndex(model).round().clamp(0, model.tickCount - 1),
          );
    final next = catchMotion ? held : model.clampEligibleIndex(index);
    _snapChip(next);
    _emitDetent(next);
    setState(() {});
  }

  void _dialPanUpdate(double index) {
    if (_dialPhase != _DialPhase.dragging) return;
    _caughtMidMotion = false;
    final next = _model.clampEligibleIndex(index);
    _snapChip(next);
    _emitDetent(next);
    setState(() {});
  }

  void _dialPanEnd(double velocityDy) {
    final cancelled = _pointerCancelled;
    _pointerCancelled = false;
    if (cancelled) {
      _dialCancel(pointerCancelled: true);
      return;
    }
    if (_dialPhase != _DialPhase.dragging) return;
    if (!mounted) return;
    final model = _model;
    final release = _chipIndex;
    final reduced = _reduceMotion;
    final snap = reduced
        ? model.nearestEligibleIndex(
            release.round().clamp(0, model.tickCount - 1),
          )
        : model.snapEligibleIndex(
            release,
            velocityDyPtPerSec: velocityDy,
            pitch: _dialPitch,
          );
    _pendingCommitId = model.previewStoryAtIndex(snap.toDouble())?.id;
    if (reduced || (release - snap).abs() < 0.001) {
      _snapChip(snap.toDouble());
      _settleDial();
      return;
    }
    _dialPhase = _DialPhase.gliding;
    _moveChip(
      snap.toDouble(),
      model.glideDuration(release.round(), snap),
      Curves.easeOutCubic,
    );
    setState(() {});
  }

  void _dialCancel({bool pointerCancelled = false}) {
    _cancelWheelTimer();
    final cancelled = pointerCancelled || _pointerCancelled;
    _pointerCancelled = false;
    if (!cancelled && _caughtMidMotion) {
      _catchTapRelease();
      return;
    }
    if (_dialPhase == _DialPhase.idle && _dragId == null) return;
    if (!mounted) return;
    _caughtMidMotion = false;
    _pendingCommitId = null;
    _dragId = null;
    widget.onPreview(null);
    final target = _showingIndex(_model);
    final reduced = _reduceMotion;
    if (reduced || (_chipIndex - target).abs() < 0.001) {
      _snapChip(target);
      _dialPhase = _DialPhase.idle;
      _lastDetent = null;
      setState(() {});
      return;
    }
    _dialPhase = _DialPhase.cancelling;
    _moveChip(target, _followDuration, Curves.easeOutCubic);
    setState(() {});
  }

  void _emitDetent(double index) {
    final model = _model;
    if (model.tickCount == 0) return;
    final eligible = model.nearestEligibleIndex(
      index.round().clamp(0, model.tickCount - 1),
    );
    if (eligible == _lastDetent) return;
    _lastDetent = eligible;
    final id = model.previewStoryAtIndex(eligible.toDouble())?.id;
    if (id == null) return;
    _dragId = id;
    widget.onPreview(id);
    HapticFeedback.selectionClick();
  }

  void _onChipTick() {
    if (_dialPhase != _DialPhase.gliding) return;
    _emitDetent(_chipIndex);
  }

  void _onChipStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed) return;
    if (_dialPhase == _DialPhase.gliding) _settleDial();
    if (_dialPhase == _DialPhase.cancelling) {
      _dialPhase = _DialPhase.idle;
      _lastDetent = null;
      setState(() {});
    }
  }

  void _settleDial() {
    final id = _pendingCommitId;
    _pendingCommitId = null;
    _caughtMidMotion = false;
    _dragId = null;
    _lastDetent = null;
    _dialPhase = _DialPhase.idle;
    setState(() {});
    if (id == null) return;
    _selfId = id;
    widget.onCommit(id);
  }

  void _cancelWheelTimer() {
    _wheelTimer?.cancel();
    _wheelTimer = null;
    _wheelGeneration += 1;
  }

  void _onDialPointerSignal(PointerSignalEvent event, double pitch) {
    if (event is! PointerScrollEvent) return;
    if (event.scrollDelta.dy == 0) return;
    final keys = HardwareKeyboard.instance;
    if (keys.isControlPressed || keys.isMetaPressed) return;
    GestureBinding.instance.pointerSignalResolver.register(event, (resolved) {
      _applyDialWheel(resolved as PointerScrollEvent, pitch);
    });
  }

  void _applyDialWheel(PointerScrollEvent event, double pitch) {
    event.respond(allowPlatformDefault: false);
    final model = _model;
    if (model.firstEligibleIndex == model.lastEligibleIndex) return;
    if (!mounted) return;
    _dialPitch = pitch;
    if (_chip.isAnimating || _dialPhase != _DialPhase.idle) {
      final held = _chipIndex;
      _chip.stop();
      _pendingCommitId = null;
      _snapChip(held);
    }
    final pt = TimeScrubberModel.chipCenterDyFromIndex(_chipIndex, pitch);
    final next = model.clampEligibleIndex(
      TimeScrubberModel.indexFromChipCenterDy(pt + event.scrollDelta.dy, pitch),
    );
    _dialPhase = _DialPhase.dragging;
    _snapChip(next);
    _lastDetent ??= model.nearestEligibleIndex(
      _showingIndex(model).round().clamp(0, model.tickCount - 1),
    );
    _emitDetent(next);
    _scheduleWheelSettle();
    setState(() {});
  }

  void _scheduleWheelSettle() {
    final generation = _wheelGeneration + 1;
    _wheelGeneration = generation;
    _wheelTimer?.cancel();
    _wheelTimer = Timer(_wheelSettleDelay, () => _settleWheel(generation));
  }

  void _settleWheel(int generation) {
    _wheelTimer = null;
    if (generation != _wheelGeneration) return;
    if (!mounted) return;
    final model = _model;
    final release = _chipIndex;
    final snap = _reduceMotion
        ? model.nearestEligibleIndex(
            release.round().clamp(0, model.tickCount - 1),
          )
        : model.snapEligibleIndex(
            release,
            velocityDyPtPerSec: 0,
            pitch: _dialPitch,
          );
    _pendingCommitId = model.previewStoryAtIndex(snap.toDouble())?.id;
    if (_reduceMotion || (release - snap).abs() < 0.001) {
      _snapChip(snap.toDouble());
      _settleDial();
      return;
    }
    _dialPhase = _DialPhase.gliding;
    _moveChip(snap.toDouble(), _tapDuration, Curves.easeOutCubic);
    setState(() {});
  }
}

enum _DialPhase { idle, dragging, gliding, cancelling }

class _Track extends StatelessWidget {
  const _Track({
    required this.model,
    required this.vertical,
    required this.showing,
    required this.onTap,
    required this.onDrag,
    required this.onFinish,
    required this.onCancel,
    required this.onPointerCancel,
  });

  final TimeScrubberModel model;
  final bool vertical;
  final int showing;
  final ValueChanged<double> onTap;
  final ValueChanged<double> onDrag;
  final VoidCallback onFinish;
  final VoidCallback onCancel;
  final VoidCallback onPointerCancel;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = constraints.biggest;
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: (details) => onTap(_fraction(details.localPosition, size)),
          onPanStart: (details) =>
              onDrag(_fraction(details.localPosition, size)),
          onPanUpdate: (details) =>
              onDrag(_fraction(details.localPosition, size)),
          onPanEnd: (_) => onFinish(),
          onPanCancel: onCancel,
          child: Listener(
            onPointerCancel: (_) => onPointerCancel(),
            child: ExcludeSemantics(
              child: Stack(
                children: [
                  Positioned.fill(child: _lane()),
                  _handle(size),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _lane() {
    return Flex(
      key: const Key('scrubber-ticks'),
      direction: vertical ? Axis.vertical : Axis.horizontal,
      children: [
        for (var i = 0; i < model.tickCount; i++)
          Expanded(
            child: _Bump(
              label: FamilyThreadCopy.scrubberTick(model.decadeAt(i)),
              total: model.totalAt(i),
              matched: model.matchedAt(i),
              vertical: vertical,
              focused: model.decadeAt(i) == showing,
            ),
          ),
      ],
    );
  }

  Widget _handle(Size size) {
    final along = vertical ? size.height : size.width;
    final cross = vertical ? size.width : size.height;
    final start = TimeScrubberModel.handleStart(
      along,
      model.centerFraction(showing),
    );
    final crossStart = ((cross - _handleExtent) / 2).clamp(0.0, cross);
    return Positioned(
      left: vertical ? crossStart : start,
      top: vertical ? start : crossStart,
      child: _Handle(label: FamilyThreadCopy.scrubberTick(showing)),
    );
  }

  double _fraction(Offset local, Size size) {
    final span = vertical ? size.height : size.width;
    if (span <= 0) return 0;
    final delta = vertical ? local.dy : local.dx;
    return (delta / span).clamp(0.0, 1.0);
  }
}

class _Bump extends StatelessWidget {
  const _Bump({
    required this.label,
    required this.total,
    required this.matched,
    required this.vertical,
    required this.focused,
  });

  final String label;
  final int total;
  final int matched;
  final bool vertical;
  final bool focused;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: focused ? BorderRadius.circular(8) : null,
        border: _border(),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          _Fill(matched: matched, total: total, vertical: vertical),
          Center(child: Text(label, maxLines: 1, style: _tickStyle(context))),
        ],
      ),
    );
  }

  Border? _border() {
    if (focused) return Border.all(color: albumTerracotta, width: 2);
    if (matched == total) return null;
    return Border.all(color: albumInkDim);
  }
}

class _Fill extends StatelessWidget {
  const _Fill({
    required this.matched,
    required this.total,
    required this.vertical,
  });

  final int matched;
  final int total;
  final bool vertical;

  @override
  Widget build(BuildContext context) {
    if (matched == 0 || total == 0) return const SizedBox.expand();
    final factor = matched / total;
    return FractionallySizedBox(
      alignment: vertical ? Alignment.topCenter : Alignment.centerLeft,
      widthFactor: vertical ? 1 : factor,
      heightFactor: vertical ? factor : 1,
      child: const ColoredBox(color: albumInkDim),
    );
  }
}

class _Handle extends StatelessWidget {
  const _Handle({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: _handleExtent,
      height: _handleExtent,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: albumParchment,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: albumTerracotta, width: 2),
        ),
        child: _grip(context),
      ),
    );
  }

  Widget _grip(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        const DecoratedBox(
          decoration: BoxDecoration(
            color: albumTerracotta,
            shape: BoxShape.circle,
          ),
          child: SizedBox(width: 12, height: 12),
        ),
        Text(
          label,
          key: const Key('scrubber-handle'),
          maxLines: 1,
          style: _tickStyle(context),
        ),
      ],
    );
  }
}

const _handleExtent = 44.0;
const _pillTop = 12.0;
const _tapDuration = Duration(milliseconds: 250);
const _followDuration = Duration(milliseconds: 200);
const _wheelSettleDelay = Duration(milliseconds: 150);
const _pillBottom = 56.0;
const _innerPad = 8.0;
const _chipWidth = 44.0;
const _chipHeight = 28.0;
const _phoneChipWidth = 56.0;
const _phonePitch = 64.0;
const _phonePillHeight = 44.0;
const _phonePillLeft = 16.0;
const _phoneJumpSlot = 44.0;
const _phonePillRight = 16.0 + _phoneJumpSlot + 8.0;
const _dotExtent = 4.0;
const _ringOutset = 4.0;
const _pillDecoration = ShapeDecoration(
  color: albumPillFill,
  shape: StadiumBorder(side: BorderSide(color: albumPillBorder, width: 1)),
);

TextStyle? _tickStyle(BuildContext context) {
  return Theme.of(context).textTheme.labelSmall?.copyWith(color: albumInkDim);
}

class _EmptyDialPill extends StatelessWidget {
  const _EmptyDialPill({required this.vertical});

  final bool vertical;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: vertical
          ? const EdgeInsets.fromLTRB(4, _pillTop, 4, _pillBottom)
          : const EdgeInsets.fromLTRB(_phonePillLeft, 6, _phonePillRight, 6),
      child: const DecoratedBox(
        key: Key('scrubber-pill'),
        decoration: _pillDecoration,
        child: SizedBox.expand(),
      ),
    );
  }
}

class _DialTrack extends StatelessWidget {
  const _DialTrack({
    required this.model,
    required this.chipIndex,
    required this.focus,
    required this.dragging,
    required this.onDialTapUp,
    required this.onCatchPointerUp,
    required this.onDialStart,
    required this.onDialUpdate,
    required this.onDialEnd,
    required this.onCancel,
    required this.onPointerCancel,
    required this.onPointerSignal,
  });

  final TimeScrubberModel model;
  final double chipIndex;
  final FocusNode focus;
  final bool dragging;
  final ValueChanged<double> onDialTapUp;
  final VoidCallback onCatchPointerUp;
  final void Function(double index, double pitch) onDialStart;
  final ValueChanged<double> onDialUpdate;
  final ValueChanged<double> onDialEnd;
  final VoidCallback onCancel;
  final VoidCallback onPointerCancel;
  final void Function(PointerSignalEvent event, double pitch) onPointerSignal;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = constraints.biggest;
        return MouseRegion(
          cursor: dragging
              ? SystemMouseCursors.grabbing
              : SystemMouseCursors.grab,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapUp: (details) =>
                onDialTapUp(_fraction(details.localPosition, size)),
            onPanStart: (details) => onDialStart(
              _indexAt(details.localPosition, size),
              _pitch(size),
            ),
            onPanUpdate: (details) =>
                onDialUpdate(_indexAt(details.localPosition, size)),
            onPanEnd: (details) =>
                onDialEnd(details.velocity.pixelsPerSecond.dy),
            onPanCancel: onCancel,
            child: Listener(
              behavior: HitTestBehavior.opaque,
              onPointerUp: (_) => onCatchPointerUp(),
              onPointerCancel: (_) => onPointerCancel(),
              onPointerSignal: (event) => onPointerSignal(event, _pitch(size)),
              child: ExcludeSemantics(child: _pill()),
            ),
          ),
        );
      },
    );
  }

  Widget _pill() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, _pillTop, 4, _pillBottom),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: -_ringOutset,
            right: -_ringOutset,
            top: -_ringOutset,
            bottom: -_ringOutset,
            child: ListenableBuilder(
              listenable: focus,
              builder: (context, _) => _pillRing(focus),
            ),
          ),
          DecoratedBox(
            key: const Key('scrubber-pill'),
            decoration: _pillDecoration,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: _innerPad),
              child: _DialSlots(model: model, chipIndex: chipIndex),
            ),
          ),
        ],
      ),
    );
  }

  double _fraction(Offset local, Size size) {
    final top = _pillTop + _innerPad;
    final inner = size.height - top - _pillBottom - _innerPad;
    if (inner <= 0) return 0;
    return ((local.dy - top) / inner).clamp(0.0, 1.0);
  }

  double _pitch(Size size) {
    if (model.tickCount == 0) return 1;
    final inner = size.height - _pillTop - _pillBottom - 2 * _innerPad;
    if (inner <= 0) return 1;
    return inner / model.tickCount;
  }

  double _indexAt(Offset local, Size size) {
    final dy = local.dy - _pillTop - _innerPad;
    return model.clampEligibleIndex(
      TimeScrubberModel.indexFromChipCenterDy(dy, _pitch(size)),
    );
  }
}

class _DialSlots extends StatelessWidget {
  const _DialSlots({required this.model, required this.chipIndex});

  final TimeScrubberModel model;
  final double chipIndex;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final pitch = constraints.maxHeight / model.tickCount;
        return Stack(
          clipBehavior: Clip.none,
          children: [
            _labels(pitch),
            ..._dots(pitch, constraints.maxWidth),
            _chip(pitch, constraints.maxWidth),
          ],
        );
      },
    );
  }

  Widget _labels(double pitch) {
    return Column(
      key: const Key('scrubber-ticks'),
      children: [
        for (var i = 0; i < model.tickCount; i++)
          SizedBox(
            height: pitch,
            child: Center(child: _label(i)),
          ),
      ],
    );
  }

  List<Widget> _dots(double pitch, double width) {
    return [
      for (var i = 0; i < model.tickCount - 1; i++)
        Positioned(
          top: (i + 1) * pitch - _dotExtent / 2,
          left: (width - _dotExtent) / 2,
          child: const ExcludeSemantics(
            child: DecoratedBox(
              key: Key('scrubber-gap-dot'),
              decoration: BoxDecoration(
                color: albumInkFaint,
                shape: BoxShape.circle,
              ),
              child: SizedBox(width: _dotExtent, height: _dotExtent),
            ),
          ),
        ),
    ];
  }

  Widget _chip(double pitch, double width) {
    final index = chipIndex.clamp(0, (model.tickCount - 1).toDouble());
    final slot = model.nearestEligibleIndex(
      index.round().clamp(0, model.tickCount - 1),
    );
    final decade = model.decadeAt(slot);
    return Positioned(
      top: index * pitch + (pitch - _chipHeight) / 2,
      left: (width - _chipWidth) / 2,
      child: _chipFace(FamilyThreadCopy.scrubberTick(decade)),
    );
  }

  Widget _label(int index) {
    final eligible = model.isEligibleAt(index);
    return Text(
      FamilyThreadCopy.scrubberTick(model.decadeAt(index)),
      maxLines: 1,
      softWrap: false,
      style: GoogleFonts.sourceSans3(
        fontSize: 12,
        fontWeight: eligible ? FontWeight.w600 : FontWeight.w400,
        color: eligible ? albumMossInk : albumInkDim,
      ),
    );
  }
}

class _CentredDialTrack extends StatelessWidget {
  const _CentredDialTrack({
    required this.model,
    required this.chipIndex,
    required this.axis,
    required this.pitch,
    required this.chipWidth,
    required this.focus,
    required this.onDialTapUp,
    required this.onCatchPointerUp,
    required this.onDialStart,
    required this.onDialDelta,
    required this.onDialEnd,
    required this.onCancel,
    required this.onPointerCancel,
  });

  final TimeScrubberModel model;
  final double chipIndex;
  final Axis axis;
  final double pitch;
  final double chipWidth;
  final FocusNode focus;
  final ValueChanged<double> onDialTapUp;
  final VoidCallback onCatchPointerUp;
  final void Function(double index, double pitch) onDialStart;
  final ValueChanged<double> onDialDelta;
  final ValueChanged<double> onDialEnd;
  final VoidCallback onCancel;
  final VoidCallback onPointerCancel;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = constraints.biggest;
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: (details) =>
              onDialTapUp(_fraction(details.localPosition, size)),
          onPanStart: (_) => onDialStart(chipIndex, pitch),
          onPanUpdate: (details) => onDialDelta(details.delta.dx),
          onPanEnd: (details) =>
              onDialEnd(-details.velocity.pixelsPerSecond.dx),
          onPanCancel: onCancel,
          child: Listener(
            behavior: HitTestBehavior.opaque,
            onPointerUp: (_) => onCatchPointerUp(),
            onPointerCancel: (_) => onPointerCancel(),
            child: ExcludeSemantics(child: _pill()),
          ),
        );
      },
    );
  }

  Widget _pill() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(_phonePillLeft, 6, _phonePillRight, 6),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: -_ringOutset,
            right: -_ringOutset,
            top: -_ringOutset,
            bottom: -_ringOutset,
            child: ListenableBuilder(
              listenable: focus,
              builder: (context, _) => _pillRing(focus),
            ),
          ),
          DecoratedBox(
            key: const Key('scrubber-pill'),
            decoration: _pillDecoration,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(_phonePillHeight / 2),
              clipBehavior: Clip.hardEdge,
              child: _CentredDialSlots(
                model: model,
                chipIndex: chipIndex,
                axis: axis,
                pitch: pitch,
                chipWidth: chipWidth,
              ),
            ),
          ),
        ],
      ),
    );
  }

  double _fraction(Offset local, Size size) {
    final centre =
        _phonePillLeft + (size.width - _phonePillLeft - _phonePillRight) / 2;
    final index = TimeScrubberModel.indexFromCentredTap(
      local: local.dx,
      centre: centre,
      chipIndex: chipIndex,
      pitch: pitch,
    );
    if (model.tickCount <= 1) return 0;
    return ((index + 0.5) / model.tickCount).clamp(0.0, 1.0);
  }
}

class _CentredDialSlots extends StatelessWidget {
  const _CentredDialSlots({
    required this.model,
    required this.chipIndex,
    required this.axis,
    required this.pitch,
    required this.chipWidth,
  });

  final TimeScrubberModel model;
  final double chipIndex;
  final Axis axis;
  final double pitch;
  final double chipWidth;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final shift = TimeScrubberModel.centredDialShift(chipIndex, pitch);
        final along = axis == Axis.horizontal
            ? constraints.maxWidth / 2 + shift
            : constraints.maxHeight / 2 + shift;
        return Stack(
          clipBehavior: Clip.hardEdge,
          children: [
            _row(along, constraints.biggest),
            Center(child: _chip()),
          ],
        );
      },
    );
  }

  Widget _row(double along, Size size) {
    final length = pitch * model.tickCount;
    final row = axis == Axis.horizontal
        ? SizedBox(width: length, height: size.height, child: _slots())
        : SizedBox(width: size.width, height: length, child: _slots());
    return Positioned(
      left: axis == Axis.horizontal ? along : 0,
      top: axis == Axis.horizontal ? 0 : along,
      child: row,
    );
  }

  Widget _slots() {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Flex(
          key: const Key('scrubber-ticks'),
          direction: axis,
          children: [
            for (var i = 0; i < model.tickCount; i++)
              SizedBox(
                width: axis == Axis.horizontal ? pitch : null,
                height: axis == Axis.vertical ? pitch : null,
                child: Center(child: _label(i)),
              ),
          ],
        ),
        ..._dots(),
      ],
    );
  }

  List<Widget> _dots() {
    return [
      for (var i = 0; i < model.tickCount - 1; i++)
        Positioned(
          left: axis == Axis.horizontal ? (i + 1) * pitch - _dotExtent / 2 : 0,
          right: axis == Axis.horizontal ? null : 0,
          top: axis == Axis.vertical ? (i + 1) * pitch - _dotExtent / 2 : 0,
          bottom: axis == Axis.vertical ? null : 0,
          child: Center(child: _dot()),
        ),
    ];
  }

  Widget _dot() {
    return const ExcludeSemantics(
      child: DecoratedBox(
        key: Key('scrubber-gap-dot'),
        decoration: BoxDecoration(color: albumInkFaint, shape: BoxShape.circle),
        child: SizedBox(width: _dotExtent, height: _dotExtent),
      ),
    );
  }

  Widget _chip() {
    final index = chipIndex.clamp(0, (model.tickCount - 1).toDouble());
    final slot = model.nearestEligibleIndex(
      index.round().clamp(0, model.tickCount - 1),
    );
    return _chipFace(
      FamilyThreadCopy.scrubberTick(model.decadeAt(slot)),
      width: chipWidth,
    );
  }

  Widget _label(int index) {
    final eligible = model.isEligibleAt(index);
    return Text(
      FamilyThreadCopy.scrubberTick(model.decadeAt(index)),
      maxLines: 1,
      softWrap: false,
      style: GoogleFonts.sourceSans3(
        fontSize: 12,
        fontWeight: eligible ? FontWeight.w600 : FontWeight.w400,
        color: eligible ? albumMossInk : albumInkDim,
      ),
    );
  }
}

Widget _pillRing(FocusNode focus) {
  return IgnorePointer(
    child: DecoratedBox(
      key: const Key('scrubber-pill-ring'),
      decoration: ShapeDecoration(
        shape: StadiumBorder(
          side: BorderSide(
            color: focus.hasFocus ? albumTerracotta : albumBackdropClear,
            width: 2,
          ),
        ),
      ),
    ),
  );
}

Widget _chipFace(String label, {double width = _chipWidth}) {
  return SizedBox(
    width: width,
    height: _chipHeight,
    child: DecoratedBox(
      key: const Key('scrubber-handle'),
      decoration: const ShapeDecoration(
        color: albumTerracotta,
        shape: StadiumBorder(),
      ),
      child: Center(
        child: Text(
          label,
          maxLines: 1,
          softWrap: false,
          style: GoogleFonts.sourceSans3(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: albumWhite,
          ),
        ),
      ),
    ),
  );
}
