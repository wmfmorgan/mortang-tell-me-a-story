import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/theme/album_theme.dart';
import '../../data/stories_api.dart';
import 'family_thread_copy.dart';
import 'jump_to_year_button.dart';
import 'jump_to_year_dialog.dart';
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
  final _jumpFocus = FocusNode(debugLabel: 'jump-to-year');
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
    _jumpFocus.dispose();
    super.dispose();
    if (!pending) return;
    WidgetsBinding.instance.addPostFrameCallback((_) => preview(null));
  }

  @override
  Widget build(BuildContext context) {
    if (widget.loading) {
      return _withJump(
        _EmptyDialPill(vertical: widget.vertical),
        enabled: false,
      );
    }
    final model = _model;
    if (model.isEmpty) return const SizedBox.shrink();
    return _withJump(_live(model), enabled: true);
  }

  Widget _withJump(Widget dial, {required bool enabled}) {
    final jump = JumpToYearButton(
      focusNode: _jumpFocus,
      onPressed: enabled ? _openJump : null,
    );
    final orderedJump = widget.vertical
        ? FocusTraversalOrder(order: const NumericFocusOrder(2), child: jump)
        : jump;
    final orderedDial = widget.vertical
        ? FocusTraversalOrder(order: const NumericFocusOrder(5), child: dial)
        : dial;
    return Stack(
      children: [
        orderedDial,
        if (widget.vertical)
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: 44,
            child: Center(child: orderedJump),
          )
        else
          Positioned(right: 16, top: 6, child: orderedJump),
      ],
    );
  }

  Future<void> _openJump() async {
    final model = _model;
    if (model.isEmpty) return;
    final id = await JumpToYearDialog.show(
      context,
      minYear: model.minYear,
      maxYear: model.maxYear,
      resolveStoryId: (year) => _model.jumpStoryIdForYear(year),
    );
    if (!mounted) return;
    _scheduleJumpFocus();
    if (id == null) return;
    _commitTo(id);
    _scheduleJumpFocus();
  }

  /// Route pop and thread commit can move primary focus on later frames.
  void _scheduleJumpFocus() {
    _jumpFocus.requestFocus();
    for (var pass = 0; pass < 3; pass++) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _jumpFocus.requestFocus();
      });
    }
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
    if (!widget.vertical) {
      return _centredTrack(
        model,
        Axis.horizontal,
        _phonePitch,
        _phoneChipWidth,
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        if (_desktopStep(constraints.biggest, model.tickCount) <
            _minSlotPitch) {
          return _centredTrack(model, Axis.vertical, _minSlotPitch, _chipWidth);
        }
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
      },
    );
  }

  Widget _centredTrack(
    TimeScrubberModel model,
    Axis axis,
    double pitch,
    double chipWidth,
  ) {
    return _CentredDialTrack(
      model: model,
      chipIndex: _chipIndex,
      axis: axis,
      pitch: pitch,
      chipWidth: chipWidth,
      focus: _focus,
      dragging: _dialPhase == _DialPhase.dragging,
      onDialTapUp: _dialTapUp,
      onCatchPointerUp: _onDialPointerUp,
      onDialStart: _dialPanStart,
      onDialDelta: _centredPanDelta,
      onDialEnd: _dialPanEnd,
      onCancel: _dialCancel,
      onPointerCancel: () => _pointerCancelled = true,
      onPointerSignal: _onDialPointerSignal,
    );
  }

  void _centredPanDelta(double delta) {
    _dialPanUpdate(_model.clampEligibleIndex(_chipIndex - delta / _dialPitch));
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

const _pillTop = 12.0;
const _tapDuration = Duration(milliseconds: 250);
const _followDuration = Duration(milliseconds: 200);
const _wheelSettleDelay = Duration(milliseconds: 150);
const _pillBottom = 56.0;
const _innerPad = 8.0;
const _chipWidth = 44.0;
const _chipHeight = 28.0;
const _minSlotPitch = 44.0;
const _pillWidth = 48.0;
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

double _desktopStep(Size size, int ticks) {
  if (ticks == 0) return 1;
  final inner = size.height - _pillTop - _pillBottom - 2 * _innerPad;
  if (inner <= 0) return 1;
  return inner / ticks;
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
            child: Center(child: _decadeLabel(model, i)),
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
          child: _gapDot(),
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
}

class _CentredDialTrack extends StatelessWidget {
  const _CentredDialTrack({
    required this.model,
    required this.chipIndex,
    required this.axis,
    required this.pitch,
    required this.chipWidth,
    required this.focus,
    required this.dragging,
    required this.onDialTapUp,
    required this.onCatchPointerUp,
    required this.onDialStart,
    required this.onDialDelta,
    required this.onDialEnd,
    required this.onCancel,
    required this.onPointerCancel,
    required this.onPointerSignal,
  });

  final TimeScrubberModel model;
  final double chipIndex;
  final Axis axis;
  final double pitch;
  final double chipWidth;
  final FocusNode focus;
  final bool dragging;
  final ValueChanged<double> onDialTapUp;
  final VoidCallback onCatchPointerUp;
  final void Function(double index, double pitch) onDialStart;
  final ValueChanged<double> onDialDelta;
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
          child: _gestures(size),
        );
      },
    );
  }

  Widget _gestures(Size size) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapUp: (details) => onDialTapUp(_fraction(details.localPosition, size)),
      onPanStart: (_) => onDialStart(chipIndex, pitch),
      onPanUpdate: (details) => onDialDelta(_panDelta(details.delta)),
      onPanEnd: (details) => onDialEnd(_flickVelocity(details.velocity)),
      onPanCancel: onCancel,
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerUp: (_) => onCatchPointerUp(),
        onPointerCancel: (_) => onPointerCancel(),
        onPointerSignal: (event) => onPointerSignal(event, pitch),
        child: ExcludeSemantics(child: _pill()),
      ),
    );
  }

  Widget _pill() {
    return Padding(
      padding: _pillPadding,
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
              borderRadius: BorderRadius.circular(_clipRadius),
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

  EdgeInsets get _pillPadding => axis == Axis.vertical
      ? const EdgeInsets.fromLTRB(4, _pillTop, 4, _pillBottom)
      : const EdgeInsets.fromLTRB(_phonePillLeft, 6, _phonePillRight, 6);

  double get _clipRadius =>
      axis == Axis.vertical ? _pillWidth / 2 : _phonePillHeight / 2;

  double _panDelta(Offset delta) => axis == Axis.vertical ? delta.dy : delta.dx;

  double _flickVelocity(Velocity velocity) {
    final v = velocity.pixelsPerSecond;
    return axis == Axis.vertical ? -v.dy : -v.dx;
  }

  double _fraction(Offset local, Size size) {
    final index = TimeScrubberModel.indexFromCentredTap(
      local: axis == Axis.vertical ? local.dy : local.dx,
      centre: _pillCentre(size),
      chipIndex: chipIndex,
      pitch: pitch,
    );
    if (model.tickCount <= 1) return 0;
    return ((index + 0.5) / model.tickCount).clamp(0.0, 1.0);
  }

  double _pillCentre(Size size) {
    if (axis == Axis.vertical) {
      return _pillTop + (size.height - _pillTop - _pillBottom) / 2;
    }
    return _phonePillLeft + (size.width - _phonePillLeft - _phonePillRight) / 2;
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
                child: Center(child: _decadeLabel(model, i)),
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
          child: Center(child: _gapDot()),
        ),
    ];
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
}

Widget _gapDot() {
  return const ExcludeSemantics(
    child: DecoratedBox(
      key: Key('scrubber-gap-dot'),
      decoration: BoxDecoration(color: albumInkFaint, shape: BoxShape.circle),
      child: SizedBox(width: _dotExtent, height: _dotExtent),
    ),
  );
}

Widget _decadeLabel(TimeScrubberModel model, int index) {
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
