import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/theme/album_theme.dart';
import '../../data/family_thread_density.dart';
import '../../data/photos_api.dart';
import '../../data/stories_api.dart';
import 'beat_node.dart';
import 'chip_connector.dart';
import 'family_thread_copy.dart';
import 'no_match_card.dart';
import 'thread_band.dart';
import 'thread_beat.dart';
import 'thread_beat_model.dart';
import 'thread_beat_tile.dart';
import 'thread_center.dart';
import 'thread_centre_sliver.dart';
import 'thread_settle_size.dart';
import 'thread_focus.dart';
import 'thread_keyboard.dart';
import 'thread_photo_cache.dart';
import 'thread_filter.dart';
import 'thread_pointer_handler.dart';
import 'thread_row_metrics.dart'
    show
        threadBandLane,
        threadContentLead,
        threadExpandedChipRoom,
        threadFocusedChipGap,
        threadLandmarkFont,
        ThreadLayoutMode,
        threadLayoutMode,
        threadOuterMargin,
        threadReadCentreMinWidth,
        threadSideColumn,
        threadSideGap,
        threadSingleSideColumn,
        threadSingleSideTail;
import 'thread_rows.dart';
import 'year_chip.dart';

const threadPhoneBreakpoint = 600.0;

/// Lead plus half the 28px band lane puts the spine centre at 32.
const _phoneLeadWidth = 18.0;

/// Single-side content column: 72 from the left; tail is 16 or 24 by width.
const _phoneContentStart = threadContentLead;
const _phoneContentInset =
    _phoneContentStart - _phoneLeadWidth - threadBandLaneSingle;
const _fadeDuration = Duration(milliseconds: 150);
const _settleDuration = Duration(milliseconds: 200);
const _scrubberJumpDuration = Duration(milliseconds: 250);

/// How close settle.value must be to 0 or 1 to count as that edge.
const _settleEdgeSlack = 0.001;

class ThreadView extends StatefulWidget {
  const ThreadView({
    super.key,
    required this.stories,
    this.density = FamilyThreadDensity.browse,
    this.focusStoryId,
    this.onFocusChanged,
    this.onHighlightChanged,
    this.onRestPersist,
    this.onDensityDelta,
    this.onBeat,
    this.onCard,
    this.onOpen,
    this.onMore,
    this.ringToken = 0,
    this.focusRequest = 0,
    this.scrubberJump = 0,
    this.now,
    this.filter = ThreadFilter.cleared,
    this.onClearFilter,
    this.photos,
    this.photoCache,
    this.overviewFamilyName,
  });

  final List<Story> stories;

  /// Overview, Browse, or Read. Defaults to Browse.
  final FamilyThreadDensity density;

  /// Story to keep on the focus line. Null centres the newest story.
  final String? focusStoryId;

  /// Reports the story after an intentional jump or tap.
  final ValueChanged<String>? onFocusChanged;

  /// Reports the paint-only highlight while the thread is free-scrolling.
  final ValueChanged<String>? onHighlightChanged;

  /// Reports the highlighted story 150ms after scroll rests, without moving it.
  final ValueChanged<String>? onRestPersist;

  final ValueChanged<int>? onDensityDelta;
  final void Function(ThreadBeat beat, {required bool focused})? onBeat;
  final ValueChanged<ThreadBeat>? onCard;
  final VoidCallback? onOpen;
  final ValueChanged<ThreadBeat>? onMore;
  final int ringToken;
  final int focusRequest;

  /// Increments on a scrubber tap or key commit so the next settle uses 250ms.
  final int scrubberJump;
  final Duration Function()? now;
  final ThreadFilter filter;
  final VoidCallback? onClearFilter;
  final PhotosGateway Function()? photos;
  final ThreadPhotoCache? photoCache;

  /// Family display name for Overview caption (FT-26). Overview density only.
  final String? overviewFamilyName;

  @override
  State<ThreadView> createState() => _ThreadViewState();
}

class _ThreadViewState extends State<ThreadView> with TickerProviderStateMixin {
  final _scroll = ScrollController();
  final _centerKey = GlobalKey();
  final _rowKeys = <String, GlobalKey>{};
  final _built = <int, BuildContext>{};
  late final AnimationController _fade;
  late final AnimationController _settle;
  late ThreadBeatModel _model;
  late List<ThreadBeat> _beats;
  late ThreadRows _rows;
  String? _focusId;
  String? _announcement;
  var _anchorIndex = 0;
  var _focusIndex = 0;
  var _highlightIndex = 0;
  Timer? _restTimer;
  var _centreGeneration = 0;
  var _centreDeltas = true;
  var _holdTop = false;
  double? _laidWidth;
  var _heldWidth = false;
  var _widthReleaseScheduled = false;
  var _userMoved = false;
  var _revealing = false;
  var _livePin = false;
  final _pointers = <int>{};
  Map<String, int>? _pinnedSide;
  late List<int> _sideRanks;
  var _revealToken = 0;
  var _noneMatch = false;
  int? _collapsing;
  double? _collapsingFrom;
  double? _focusFrom;
  var _revealSpan = _settleDuration;
  Curve _settleCurve = Curves.easeOut;
  _SettleDrive? _drive;

  @override
  void initState() {
    super.initState();
    _loadBeats(rebuildModel: true, regroup: true);
    _fade = AnimationController(vsync: this, duration: _fadeDuration, value: 1);
    _settle =
        AnimationController(vsync: this, duration: _settleDuration, value: 1)
          ..addListener(_onSettleTick)
          ..addStatusListener(_onSettleDone);
    if (_beats.isEmpty) return;
    _reanchor(target: _beats[_indexOfFocus()]);
  }

  @override
  void didUpdateWidget(ThreadView oldWidget) {
    super.didUpdateWidget(oldWidget);
    final storiesChanged = !identical(oldWidget.stories, widget.stories);
    final densityChanged = oldWidget.density != widget.density;
    final focusChanged = oldWidget.focusStoryId != widget.focusStoryId;
    final filterChanged = oldWidget.filter != widget.filter;
    final jumpChanged = oldWidget.scrubberJump != widget.scrubberJump;
    if (!storiesChanged &&
        !densityChanged &&
        !focusChanged &&
        !filterChanged &&
        !jumpChanged) {
      return;
    }
    if (focusChanged &&
        widget.focusStoryId == _focusId &&
        !storiesChanged &&
        !densityChanged &&
        !filterChanged &&
        !jumpChanged) {
      return;
    }
    final previousFocus = _focusId;
    final heldFocus = _beatStoryId(_focusIndex);
    final heldAnchor = _beatStoryId(_anchorIndex);
    final pinnedSides = <String, int>{
      for (var i = 0; i < _beats.length; i++) _beatId(_beats[i]): _sideRanks[i],
    };
    _loadBeats(
      rebuildModel: storiesChanged,
      regroup: storiesChanged || densityChanged,
    );
    if (densityChanged) _fadeIn();
    _anchorAfterUpdate(
      storiesChanged: storiesChanged,
      densityChanged: densityChanged,
      focusChanged: focusChanged,
      filterChanged: filterChanged,
      jumpChanged: jumpChanged,
      previousFocus: previousFocus,
      heldFocus: heldFocus,
      heldAnchor: heldAnchor,
      pinnedSides: pinnedSides,
    );
    if (filterChanged ||
        (focusChanged && widget.focusStoryId != previousFocus)) {
      _announcement = _settledLabel();
    }
  }

  @override
  void dispose() {
    _restTimer?.cancel();
    _fade.dispose();
    _settle.dispose();
    _scroll.dispose();
    _bandRepaint.dispose();
    super.dispose();
  }

  void _loadBeats({required bool rebuildModel, required bool regroup}) {
    if (rebuildModel) _model = ThreadBeatModel.build(widget.stories);
    if (regroup) _beats = _model.beatsFor(widget.density);
    _rows = ThreadRows.build(_beats, widget.density, widget.filter);
    _focusId = widget.focusStoryId ?? _newestId(widget.stories);
    _noneMatch = _noStoriesMatch();
    _retargetFocus();
    final live = {for (final row in _rows.rows) _rowId(row)};
    _rowKeys.removeWhere((id, _) => !live.contains(id));
    _sideRanks = _sideRanksOf(_beats);
  }

  void _anchorAfterUpdate({
    required bool storiesChanged,
    required bool densityChanged,
    required bool focusChanged,
    required bool filterChanged,
    required bool jumpChanged,
    required String? previousFocus,
    required String? heldFocus,
    required String? heldAnchor,
    required Map<String, int> pinnedSides,
  }) {
    if (_beats.isEmpty) {
      _anchorIndex = 0;
      _focusIndex = 0;
      _highlightIndex = 0;
      _livePin = false;
      _pinnedSide = null;
      return;
    }
    final dropped = filterChanged && _filterDropped(previousFocus);
    final jump = densityChanged || dropped || focusChanged;
    if (storiesChanged && !jump && _motionBusy()) {
      _livePin = true;
      final kept = _pinnedSide;
      _pinnedSide = kept == null ? pinnedSides : {...pinnedSides, ...kept};
      _focusIndex = _beatIndex(heldFocus);
      _anchorIndex = _beatIndex(heldAnchor);
      _highlightIndex = _focusIndex;
      return;
    }
    _livePin = false;
    _pinnedSide = null;
    if (_tryScrubberJump(jumpChanged, focusChanged)) {
      _highlightIndex = _focusIndex;
      return;
    }
    _settleCurve = Curves.easeOut;
    if (storiesChanged || filterChanged || jump) {
      _reanchor(target: _beats[_indexOfFocus()]);
    }
  }

  bool _tryScrubberJump(bool jumpChanged, bool focusChanged) {
    if (!jumpChanged || !focusChanged) return false;
    if (MediaQuery.disableAnimationsOf(context)) return false;
    return _beginScrubberJump();
  }

  bool _beginScrubberJump() {
    if (_beats.isEmpty) return false;
    final target = _indexOfFocus();
    final row = _rowContext(target);
    if (row == null) return false;
    _holdTop = false;
    _armSettle(_focusIndex, target);
    _focusIndex = target;
    _highlightIndex = target;
    _runSettle(duration: _scrubberJumpDuration, curve: Curves.easeInOutCubic);
    _drive ??= _measureDrive();
    return true;
  }

  int _beatIndex(String? id) {
    if (id == null || _beats.isEmpty) return 0;
    final index = threadBeatIndex(_beats, id);
    return index < 0 ? _beats.length - 1 : index;
  }

  String? _beatStoryId(int index) {
    if (index < 0 || index >= _beats.length) return _focusId;
    return ThreadFocus.representative(
      _beats[index],
      previousFocusId: _focusId,
    ).id;
  }

  bool _motionBusy() {
    if (_settle.isAnimating || _revealing || _pointers.isNotEmpty) return true;
    return _scroll.hasClients && _scroll.position.isScrollingNotifier.value;
  }

  void _pressDown(PointerDownEvent event) {
    _pointers.add(event.pointer);
  }

  void _pressUp(PointerUpEvent event) {
    _liftPointer(event.pointer);
  }

  void _pressCancel(PointerCancelEvent event) {
    _liftPointer(event.pointer);
  }

  void _liftPointer(int pointer) {
    _pointers.remove(pointer);
    if (_pointers.isNotEmpty || _userMoved || !_livePin || _motionBusy()) {
      return;
    }
    _releaseHeldPin();
  }

  bool _releaseLivePin() {
    if (!_livePin || _beats.isEmpty || _motionBusy()) return false;
    setState(() {
      _livePin = false;
      _pinnedSide = null;
      _reanchor(target: _beats[_indexOfFocus()]);
    });
    return true;
  }

  void _releaseHeldPin() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _releaseLivePin();
    });
  }

  bool _filterDropped(String? previousFocus) {
    final story = _storyById(previousFocus);
    return story != null && !widget.filter.matches(story);
  }

  // Width holds defer re-anchor; release runs outside layout.
  void _noteWidth(double width) {
    if (_laidWidth == width) return;
    final known = _laidWidth != null;
    _laidWidth = width;
    if (!known) return;
    _heldWidth = true;
    if (_widthMayCentre) _scheduleReleaseHeldWidth();
  }

  bool get _widthMayCentre => _atRest && !_revealing && !_settle.isAnimating;

  void _scheduleReleaseHeldWidth() {
    if (_widthReleaseScheduled) return;
    _widthReleaseScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _widthReleaseScheduled = false;
      if (!mounted) return;
      _releaseHeldWidth();
    });
  }

  void _releaseHeldWidth() {
    if (!mounted || !_heldWidth || !_widthMayCentre || _beats.isEmpty) return;
    setState(() {
      _heldWidth = false;
      _reanchor(target: _beats[_indexOfFocus()]);
    });
  }

  /// New anchor is [target]. Later height changes still correct.
  void _reanchor({required ThreadBeat target}) {
    _holdTop = false;
    _centreDeltas = true;
    _placeAnchor(target);
  }

  /// New anchor is [target]. The one-shot centre lands, then deltas stay off.
  void _reanchorAtRest({required ThreadBeat target}) {
    _holdTop = false;
    _centreDeltas = false;
    _placeAnchor(target);
  }

  void _placeAnchor(ThreadBeat target) {
    final index = _beats.indexOf(target);
    final landed = index < 0 ? _indexOfFocus() : index;
    _anchorIndex = landed;
    _focusIndex = landed;
    _highlightIndex = landed;
    _centreGeneration += 1;
    _revealToken += 1;
    _userMoved = false;
    _clearSettle();
    if (!_scroll.hasClients) return;
    final position = _scroll.position;
    // correctPixels(0) does not notify, so snap does not see a scroll end.
    // goIdle is only on ScrollPositionWithSingleContext and drops animateTo before that reset.
    if (position is ScrollPositionWithSingleContext) position.goIdle();
    position.correctPixels(0);
  }

  void _retargetFocus() {
    final current = _storyById(_focusId);
    if (current == null || widget.filter.matches(current)) return;
    final matched = <Story>[
      for (final story in widget.stories)
        if (widget.filter.matches(story)) story,
    ];
    if (matched.isEmpty) return;
    final anchor = current.publishedStart;
    final nearest = ThreadFocus.nearestInTime(matched, anchor);
    if (nearest == null) return;
    _focusId = nearest.id;
    final id = nearest.id;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      widget.onFocusChanged?.call(id);
    });
  }

  Story? _storyById(String? id) {
    if (id == null) return null;
    for (final story in widget.stories) {
      if (story.id == id) return story;
    }
    return null;
  }

  void _fadeIn() {
    if (MediaQuery.disableAnimationsOf(context)) {
      _fade.value = 1;
      return;
    }
    _fade.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    if (_noneMatch) {
      return NoMatchCard(onClear: widget.onClearFilter);
    }
    return ThreadKeyboard(
      onBeat: _moveBeat,
      beatCount: _beats.length,
      currentIndex: () => _focusIndex,
      matches: _matchesIndex,
      onDensityDelta: widget.onDensityDelta,
      onDrill: widget.onBeat == null ? null : _drill,
      focusRequest: widget.focusRequest,
      child: _scene(),
    );
  }

  bool _noStoriesMatch() {
    if (!widget.filter.isActive) return false;
    return widget.filter.countStories(widget.stories).n == 0;
  }

  void _drill() {
    if (_beats.isEmpty) return;
    widget.onBeat?.call(_beats[_focusIndex], focused: true);
  }

  final _sceneStackKey = GlobalKey();

  Widget _scene() {
    return LayoutBuilder(
      builder: (context, constraints) {
        _noteWidth(constraints.maxWidth);
        final phone = _rowPhone(constraints.maxWidth);
        final spineCenter = phone
            ? _phoneLeadWidth + threadBandLaneSingle / 2
            : constraints.maxWidth / 2;
        return Stack(
          key: _sceneStackKey,
          children: [
            Positioned.fill(
              child: IgnorePointer(
                child: RepaintBoundary(
                  key: const ValueKey('thread-scene-band'),
                  child: CustomPaint(
                    painter: ThreadSceneBandPainter(
                      ThreadBandPaintData(
                        repaint: _bandRepaint,
                        scroll: _scroll,
                        singleSide: phone,
                        spineCenterX: spineCenter,
                        stackKey: _sceneStackKey,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            FadeTransition(
              opacity: _fade,
              child: _list(
                context,
                constraints.maxHeight,
                constraints.maxWidth,
              ),
            ),
            if (_announcement != null)
              _FocusAnnouncement(key: ValueKey(_focusId), _announcement!),
          ],
        );
      },
    );
  }

  double _threadHeight = 0;
  final _bandRepaint = ThreadBandRepaint();

  Widget _list(BuildContext context, double height, double width) {
    if (_rows.rows.isEmpty) return const SizedBox.shrink();
    _threadHeight = height;
    _prepareBand();
    final wideScreen =
        MediaQuery.sizeOf(context).width >= threadPhoneBreakpoint;
    final phone = _rowPhone(width);
    final columnWidth = _columnWidth(width, phone, wide: wideScreen);
    final tail = phone ? threadSingleSideTail(wide: wideScreen) : 0.0;
    final anchor = _rows.rowOfBeat(_anchorIndex);
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: FamilyThreadCopy.threadList(widget.stories.length),
      child: Listener(
        onPointerDown: _pressDown,
        onPointerUp: _pressUp,
        onPointerCancel: _pressCancel,
        onPointerSignal: _onPointerSignal,
        child: NotificationListener<ScrollNotification>(
          onNotification: _onScroll,
          child: _ThreadScroll(
            controller: _scroll,
            center: _centerKey,
            anchor: 0.5,
            onDensityDelta: widget.onDensityDelta,
            now: widget.now,
            slivers: _slivers(
              anchor,
              height,
              phone,
              columnWidth,
              threadWidth: width,
              tail: tail,
            ),
          ),
        ),
      ),
    );
  }

  bool _rowPhone(double threadWidth) {
    if (widget.density == FamilyThreadDensity.read) {
      return threadWidth < threadReadCentreMinWidth;
    }
    return threadLayoutMode(threadWidth) == ThreadLayoutMode.singleSide;
  }

  double _columnWidth(double width, bool phone, {required bool wide}) {
    if (phone) return threadSingleSideColumn(width, wide: wide);
    return threadSideColumn(width);
  }

  List<Widget> _slivers(
    int anchor,
    double height,
    bool phone,
    double columnWidth, {
    required double threadWidth,
    required double tail,
  }) {
    final last = _rows.rows.length - 1;
    final overviewCaption =
        widget.density == FamilyThreadDensity.overview &&
        widget.overviewFamilyName != null;
    return [
      SliverToBoxAdapter(child: SizedBox(height: height / 2)),
      if (anchor > 0)
        _rowSliver(
          anchor: anchor,
          step: -1,
          count: anchor,
          phone: phone,
          columnWidth: columnWidth,
          tail: tail,
        ),
      ThreadCentreSliver(
        key: _centerKey,
        generation: _centreGeneration,
        focused: _anchorIndex == _focusIndex,
        deltas: !_heldWidth && _centreDeltas,
        alignOversizeTop: widget.density == FamilyThreadDensity.read,
        child: _rowAt(
          anchor,
          phone: phone,
          columnWidth: columnWidth,
          tail: tail,
        ),
      ),
      if (anchor < last)
        _rowSliver(
          anchor: anchor,
          step: 1,
          count: last - anchor,
          phone: phone,
          columnWidth: columnWidth,
          tail: tail,
        ),
      if (overviewCaption)
        SliverToBoxAdapter(
          child: Builder(
            builder: (context) {
              final alternating =
                  threadLayoutMode(threadWidth) == ThreadLayoutMode.alternating;
              return Padding(
                padding: EdgeInsets.fromLTRB(
                  alternating ? 24 : threadContentLead,
                  30,
                  alternating ? 24 : 16,
                  16,
                ),
                child: Text(
                  FamilyThreadCopy.overviewCaption(widget.overviewFamilyName!),
                  textAlign: alternating ? TextAlign.center : TextAlign.start,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    fontSize: 13,
                    fontStyle: FontStyle.italic,
                    color: albumInkDim,
                  ),
                ),
              );
            },
          ),
        ),
      SliverToBoxAdapter(child: SizedBox(height: height / 2)),
    ];
  }

  Widget _rowSliver({
    required int anchor,
    required int step,
    required int count,
    required bool phone,
    required double columnWidth,
    required double tail,
  }) {
    return SliverList(
      delegate: SliverChildBuilderDelegate(
        (context, index) => _rowAt(
          anchor + step * (index + 1),
          phone: phone,
          columnWidth: columnWidth,
          tail: tail,
        ),
        childCount: count,
      ),
    );
  }

  bool _matchesIndex(int index) {
    if (index < 0 || index >= _beats.length) return false;
    return widget.filter.matchesBeat(_beats[index]);
  }

  void _routeBeat(ThreadBeat beat, {required bool focused}) {
    if (!focused && widget.density != FamilyThreadDensity.overview) {
      final index = _beats.indexOf(beat);
      if (index >= 0) _expandBeatInPlace(index);
      return;
    }
    widget.onBeat?.call(beat, focused: focused);
  }

  void _expandBeatInPlace(int beatIndex) {
    if (!mounted || beatIndex < 0 || beatIndex >= _beats.length) return;
    final landed = _rows.landOn(beatIndex);
    if (landed == _focusIndex) return;
    final id = ThreadFocus.representative(
      _beats[landed],
      previousFocusId: _focusId,
      filter: widget.filter,
    ).id;
    _holdTop = true;
    _centreDeltas = false;
    _armSettle(_focusIndex, landed);
    setState(() {
      _focusId = id;
      _focusIndex = landed;
      _highlightIndex = landed;
      _announcement = _settledLabel();
    });
    _runSettle();
    widget.onFocusChanged?.call(id);
  }

  void _moveBeat(int index) {
    if (_beats.isEmpty) return;
    _holdTop = false;
    final landed = _rows.landOn(index);
    final id = ThreadFocus.representative(
      _beats[landed],
      previousFocusId: _focusId,
      filter: widget.filter,
    ).id;
    final changed = id != _focusId;
    final rowContext = _built[_rows.rowOfBeat(landed)];
    final reduced = MediaQuery.disableAnimationsOf(context);
    if (!reduced && rowContext != null && _isOnScreen(rowContext)) {
      if (changed) _armSettle(_focusIndex, landed);
      setState(() {
        _focusId = id;
        _focusIndex = landed;
        _highlightIndex = landed;
        if (changed) _announcement = _settledLabel();
      });
      if (changed) {
        _runSettle();
      } else {
        _revealAfterFrame();
      }
      if (changed) widget.onFocusChanged?.call(id);
    } else {
      _focusBeat(landed, reanchor: true, storyChangeOnly: true);
    }
  }

  void _revealAfterFrame() {
    final token = ++_revealToken;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || token != _revealToken || _beats.isEmpty) return;
      final current = _built[_rows.rowOfBeat(_focusIndex)];
      if (current == null || !current.mounted) return;
      _revealOnce(current);
    });
  }

  void _revealOnce(BuildContext rowContext) {
    if (_drive != null || _settle.value < 1) return;
    final move = _revealMove(rowContext);
    if (move == null) return;
    if (!_animateReveal(move.dy)) {
      _releaseHeldWidth();
      _reanchorIfOnLine();
    }
  }

  void _endReveal() {
    _revealing = false;
    if (!mounted) return;
    // ScrollEnd runs before isScrollingNotifier goes idle.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _releaseHeldWidth();
      _reanchorIfOnLine();
    });
    _releaseLivePin();
  }

  bool get _atRest {
    if (_pointers.isNotEmpty) return false;
    return !_scroll.hasClients || !_scroll.position.isScrollingNotifier.value;
  }

  void _reanchorIfOnLine() {
    if (_holdTop || !_atRest || _beats.isEmpty) return;
    if (_focusIndex == _anchorIndex) return;
    final row = _rowContext(_focusIndex);
    if (row == null) return;
    final move = _revealMove(row);
    if (move == null || move.dy.abs() >= threadPixelEpsilon) return;
    setState(() => _reanchorAtRest(target: _beats[_focusIndex]));
  }

  bool _animateReveal(double dy) {
    if (!_scroll.hasClients || dy.abs() < threadPixelEpsilon) return false;
    final position = _scroll.position;
    final target = (position.pixels + dy).clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );
    if ((target - position.pixels).abs() < threadPixelEpsilon) return false;
    final duration = _revealDuration();
    if (duration <= Duration.zero) return false;
    _revealing = true;
    _userMoved = false;
    _scroll.animateTo(target, duration: duration, curve: _settleCurve);
    return true;
  }

  Duration _revealDuration() {
    if (!_settle.isAnimating) return _revealSpan;
    final elapsed = _settle.lastElapsedDuration ?? Duration.zero;
    final left = _revealSpan - elapsed;
    return left.isNegative ? Duration.zero : left;
  }

  ({double dy, double height})? _revealMove(BuildContext rowContext) {
    final box = rowContext.findRenderObject();
    if (box is! RenderBox || !box.hasSize || !box.attached) return null;
    if (!_scroll.hasClients) return null;
    final viewport = RenderAbstractViewport.of(box);
    if (viewport is! RenderViewport || !viewport.hasSize) return null;
    final centre = box
        .localToGlobal(box.size.center(Offset.zero), ancestor: viewport)
        .dy;
    return (
      dy: centre - viewport.size.height * viewport.anchor,
      height: box.size.height,
    );
  }

  void _onPointerSignal(PointerSignalEvent event) {
    if (event is! PointerScrollEvent) return;
    final keys = HardwareKeyboard.instance;
    if (keys.isControlPressed || keys.isMetaPressed) return;
    _stopSettleForDrag();
    _userMoved = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _syncHighlight();
      if (_userMoved && _atRest) _armRest();
    });
  }

  bool _onScroll(ScrollNotification notification) {
    if (notification.depth != 0) return false;
    final drag = _pointerDrag(notification);
    if (notification is ScrollStartNotification) {
      _cancelRest();
      if (drag) _stopSettleForDrag();
    }
    if (notification is ScrollUpdateNotification) {
      _cancelRest();
      _syncHighlight();
    }
    if (_revealing) {
      if (notification is ScrollEndNotification) _endReveal();
      return false;
    }
    final scrolling =
        notification is ScrollStartNotification ||
        notification is ScrollUpdateNotification;
    if (scrolling && drag) {
      _userMoved = true;
      return false;
    }
    if (notification is ScrollEndNotification &&
        _livePin &&
        !_settle.isAnimating) {
      _releaseHeldPin();
      _syncHighlight();
      if (_userMoved || !_pointerDrag(notification)) _armRest();
      return false;
    }
    if (notification is ScrollEndNotification) {
      _syncHighlight();
      if (_userMoved || !_pointerDrag(notification)) _armRest();
    }
    return false;
  }

  void _cancelRest() {
    _restTimer?.cancel();
    _restTimer = null;
  }

  void _armRest() {
    _cancelRest();
    _restTimer = Timer(const Duration(milliseconds: 150), _commitRest);
  }

  void _commitRest() {
    _restTimer = null;
    if (!mounted || _beats.isEmpty) return;
    if (_scroll.hasClients && _scroll.position.isScrollingNotifier.value) {
      _armRest();
      return;
    }
    final beatIndex = _highlightIndex;
    if (beatIndex < 0 || beatIndex >= _beats.length) return;
    final id = ThreadFocus.representative(
      _beats[beatIndex],
      previousFocusId: _focusId,
      filter: widget.filter,
    ).id;
    _userMoved = false;
    setState(() => _announcement = _highlightLabel());
    widget.onRestPersist?.call(id);
  }

  void _syncHighlight() {
    if (!mounted || _beats.isEmpty) return;
    final view = context.findRenderObject();
    if (view is! RenderBox || !view.hasSize) return;
    final rowIndex = nearestOnScreen(
      built: _centers(view),
      focusLineY: view.size.height / 2,
      eligible: _rows.eligible,
    );
    if (rowIndex < 0) return;
    final beatIndex = _beatIndexAt(rowIndex);
    if (beatIndex < 0 || beatIndex == _highlightIndex) return;
    setState(() => _highlightIndex = beatIndex);
    final id = ThreadFocus.representative(
      _beats[beatIndex],
      previousFocusId: _focusId,
      filter: widget.filter,
    ).id;
    widget.onHighlightChanged?.call(id);
  }

  int _beatIndexAt(int rowIndex) {
    if (rowIndex < 0 || rowIndex >= _rows.rows.length) return -1;
    return switch (_rows.rows[rowIndex]) {
      ThreadBeatRow(:final beatIndex) => beatIndex,
      ThreadLandmarkRow() => -1,
    };
  }

  bool _focusBeat(
    int beatIndex, {
    required bool reanchor,
    bool storyChangeOnly = false,
  }) {
    if (!mounted || beatIndex < 0 || beatIndex >= _beats.length) return false;
    _holdTop = false;
    final id = ThreadFocus.representative(
      _beats[beatIndex],
      previousFocusId: _focusId,
      filter: widget.filter,
    ).id;
    final storyChanged = id != _focusId;
    final changed = storyChanged || beatIndex != _focusIndex;
    final announce = storyChangeOnly ? storyChanged : changed;
    if (!reanchor && !changed) return false;
    if (!reanchor) _armSettle(_focusIndex, beatIndex);
    setState(() {
      _focusId = id;
      if (reanchor) {
        _reanchor(target: _beats[beatIndex]);
      } else {
        _focusIndex = beatIndex;
        _highlightIndex = beatIndex;
      }
      if (announce) _announcement = _settledLabel();
    });
    if (!reanchor) _runSettle();
    if (announce) widget.onFocusChanged?.call(id);
    return changed;
  }

  List<({int index, double centerY})> _centers(RenderBox view) {
    final built = <({int index, double centerY})>[];
    final stale = <int>[];
    for (final entry in _built.entries) {
      final rowContext = entry.value;
      if (!rowContext.mounted || entry.key >= _rows.rows.length) {
        stale.add(entry.key);
        continue;
      }
      final box = rowContext.findRenderObject();
      if (box is! RenderBox || !box.attached || !box.hasSize) continue;
      final top = box.localToGlobal(Offset.zero, ancestor: view).dy;
      built.add((index: entry.key, centerY: top + box.size.height / 2));
    }
    for (final index in stale) {
      _built.remove(index);
    }
    return built;
  }

  bool _isOnScreen(BuildContext rowContext) {
    if (!rowContext.mounted) return false;
    final box = rowContext.findRenderObject();
    final view = context.findRenderObject();
    if (box is! RenderBox || view is! RenderBox) return false;
    if (!box.attached || !box.hasSize || !view.hasSize) return false;
    final top = box.localToGlobal(Offset.zero, ancestor: view).dy;
    final bottom = top + box.size.height;
    return bottom > 0 && top < view.size.height;
  }

  String _settledLabel() => _labelFor(_focusIndex);

  String _highlightLabel() => _labelFor(_highlightIndex);

  String _labelFor(int index) {
    final beat = _beats[index];
    switch (beat) {
      case DecadeBeat(:final decadeStart, :final stories):
        return FamilyThreadCopy.focusedDecade(decadeStart, stories.length);
      case YearBeat() || StoryBeat():
        final story = ThreadFocus.representative(
          beat,
          previousFocusId: _focusId,
        );
        return FamilyThreadCopy.focusedStory(
          story.publishedStart.year,
          story.title ?? '',
        );
    }
  }

  int _indexOfFocus() => _beatIndex(_focusId);

  Widget _rowAt(
    int rowIndex, {
    required bool phone,
    required double columnWidth,
    required double tail,
  }) {
    final row = _rows.rows[rowIndex];
    final child = _rowChild(
      row,
      rowIndex,
      phone: phone,
      columnWidth: columnWidth,
      tail: tail,
    );
    final rowId = _rowId(row);
    return NotificationListener<SizeChangedLayoutNotification>(
      onNotification: (notification) {
        _bandRepaint.touch();
        return false;
      },
      child: SizeChangedLayoutNotifier(
        child: KeyedSubtree(
          key: _rowKey(rowId),
          child: Builder(
            builder: (context) {
              _built[rowIndex] = context;
              return child;
            },
          ),
        ),
      ),
    );
  }

  Widget _rowChild(
    ThreadRow row,
    int rowIndex, {
    required bool phone,
    required double columnWidth,
    required double tail,
  }) {
    final band = _band(phone);
    return switch (row) {
      ThreadLandmarkRow(:final decadeStart) => _LandmarkRow(
        key: ValueKey('landmark-$decadeStart'),
        decade: decadeStart,
        phone: phone,
        contentOnLeft: _contentOnLeft(rowIndex),
        band: band,
      ),
      ThreadBeatRow(:final beat, :final beatIndex) => _beatRow(
        beat,
        beatIndex,
        rowIndex: rowIndex,
        phone: phone,
        columnWidth: columnWidth,
        tail: tail,
        band: band,
      ),
    };
  }

  GlobalKey _rowKey(String id) => _rowKeys.putIfAbsent(id, GlobalKey.new);

  String _rowId(ThreadRow row) {
    return switch (row) {
      ThreadLandmarkRow(:final decadeStart) => 'landmark-$decadeStart',
      ThreadBeatRow(:final beat) => _beatId(beat),
    };
  }

  bool _contentOnLeft(int landmarkIndex) {
    final next = landmarkIndex + 1;
    if (next >= _rows.rows.length) return true;
    final row = _rows.rows[next];
    return row is ThreadBeatRow && _sideRanks[row.beatIndex].isEven;
  }

  void _prepareBand() {
    final pitches = <double>[];
    var first = -1;
    var last = 0;
    for (var i = 0; i < _rows.rows.length; i++) {
      final row = _rows.rows[i];
      pitches.add(_nominalPitch(row));
      if (row is! ThreadBeatRow) continue;
      if (first < 0) first = i;
      last = i;
    }
    _bandRepaint.prepare(
      pitches: pitches,
      rowIds: [for (final row in _rows.rows) _rowId(row)],
      keys: [for (final row in _rows.rows) _rowKey(_rowId(row))],
      firstBeat: first < 0 ? 0 : first,
      lastBeat: last,
      oldestBeat: _oldestBeatIndex(),
    );
  }

  Widget _band(bool phone) {
    return SizedBox(width: phone ? threadBandLaneSingle : threadBandLane);
  }

  int _oldestBeatIndex() {
    var index = 0;
    var best = double.infinity;
    for (var i = 0; i < _rows.rows.length; i++) {
      final row = _rows.rows[i];
      if (row is! ThreadBeatRow) continue;
      final key = _beatSortKey(row.beat);
      if (key >= best) continue;
      best = key.toDouble();
      index = i;
    }
    return index;
  }

  double _nominalPitch(ThreadRow row) {
    return switch (row) {
      ThreadLandmarkRow() => threadPitchLandmark,
      ThreadBeatRow(:final matches) => _beatPitch(matches),
    };
  }

  double _beatPitch(bool matches) {
    if (!matches) return threadPitchNonMatching;
    return switch (widget.density) {
      FamilyThreadDensity.overview => threadPitchOverview,
      FamilyThreadDensity.browse => threadPitchBrowse,
      FamilyThreadDensity.read => threadPitchRead,
    };
  }

  Widget _beatRow(
    ThreadBeat beat,
    int beatIndex, {
    required int rowIndex,
    required bool phone,
    required double columnWidth,
    required double tail,
    required Widget band,
  }) {
    final side = _pinnedSideIndex(beat, beatIndex);
    final tile = _tile(
      beat,
      beatIndex,
      columnWidth,
      phone: phone,
      bandOnLeft: !_tileOnLeft(side, phone: phone),
    );
    final centreRead = _centreRead(beat, beatIndex, phone: phone);
    final row = centreRead
        ? _CentredReadRow(tile: tile, band: band)
        : _BeatRow(
            phone: phone,
            index: side,
            tile: tile,
            band: band,
            tail: tail,
          );
    return KeyedSubtree(
      key: ValueKey(_beatId(beat)),
      child: ThreadSettleSize(
        animation: _settle,
        from: _settleFrom(beatIndex),
        child: _marked(
          beat: beat,
          beatIndex: beatIndex,
          rowIndex: rowIndex,
          phone: phone,
          centreRead: centreRead,
          contentOnLeft: _tileOnLeft(side, phone: phone),
          row: row,
        ),
      ),
    );
  }

  Widget _marked({
    required ThreadBeat beat,
    required int beatIndex,
    required int rowIndex,
    required bool phone,
    required bool centreRead,
    required bool contentOnLeft,
    required Widget row,
  }) {
    return _BeatMarkerLayer(
      beat: beat,
      rowIndex: rowIndex,
      phone: phone,
      centreRead: centreRead,
      contentOnLeft: contentOnLeft,
      focused: beatIndex == _focusIndex,
      highlighted: beatIndex == _highlightIndex,
      matches: widget.filter.matchesBeat(beat),
      density: widget.density,
      bandRepaint: _bandRepaint,
      onBeat: widget.onBeat == null ? null : _routeBeat,
      child: row,
    );
  }

  bool _centreRead(ThreadBeat beat, int beatIndex, {required bool phone}) {
    return widget.density == FamilyThreadDensity.read &&
        !phone &&
        beatIndex == _focusIndex &&
        beat is StoryBeat;
  }

  int _pinnedSideIndex(ThreadBeat beat, int beatIndex) {
    final sides = _pinnedSide;
    final rank = _sideRanks[beatIndex];
    if (sides == null) return rank;
    return sides[_beatId(beat)] ?? rank;
  }

  double? _settleFrom(int beatIndex) {
    if (beatIndex == _collapsing) return _collapsingFrom;
    if (beatIndex == _focusIndex) return _focusFrom;
    return null;
  }

  void _armSettle(int fromBeat, int toBeat) {
    _collapsing = fromBeat;
    _collapsingFrom = _laidHeight(fromBeat);
    _focusFrom = _laidHeight(toBeat);
  }

  double? _laidHeight(int beatIndex) {
    if (beatIndex < 0 || beatIndex >= _beats.length) return null;
    final rowContext = _built[_rows.rowOfBeat(beatIndex)];
    if (rowContext == null || !rowContext.mounted) return null;
    final box = rowContext.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return null;
    return box.size.height;
  }

  void _runSettle({
    Duration duration = _settleDuration,
    Curve curve = Curves.easeOut,
  }) {
    if (MediaQuery.disableAnimationsOf(context)) {
      if (_holdTop) {
        _runHoldTopCut();
        return;
      }
      _clearSettle();
      return;
    }
    _drive = null;
    _revealSpan = duration;
    _settleCurve = curve;
    _settle.value = 0;
    _settle.animateTo(1, duration: _revealSpan, curve: _settleCurve);
    final token = ++_revealToken;
    WidgetsBinding.instance.addPostFrameCallback((_) => _captureDrive(token));
  }

  void _captureDrive(int token) {
    if (!mounted || token != _revealToken || _drive != null) return;
    if (_settle.value > _settleEdgeSlack) return;
    _drive = _measureDrive();
  }

  void _onSettleTick() {
    final drive = _drive;
    if (drive == null || !_scroll.hasClients) return;
    drive.retarget(
      _fullHeight(_focusIndex),
      _fullHeight(_collapsing),
      _settle.value,
    );
    final next = drive.p0 + drive.d * _settle.value;
    final position = _scroll.position;
    if ((position.pixels - next).abs() < threadPixelEpsilon) return;
    position.correctPixels(next);
  }

  _SettleDrive? _measureDrive() {
    if (!_scroll.hasClients) return null;
    final row = _rowContext(_focusIndex);
    if (row == null) return null;
    final move = _revealMove(row);
    final target = ThreadSettleSize.measurementOf(row);
    if (move == null || target == null) return null;
    final sign = _focusIndex >= _anchorIndex ? 1.0 : -1.0;
    final collapse = _collapseSize(sign);
    final position = _scroll.position;
    if (position is ScrollPositionWithSingleContext) position.goIdle();
    final holdTop = _holdTop;
    return _SettleDrive(
      p0: position.pixels,
      dy0: holdTop ? 0 : move.dy,
      sign: sign,
      fromT: target.from ?? target.full,
      fromC: collapse?.from,
      cBetween: collapse?.between ?? false,
      fullT: target.full,
      fullC: collapse?.full,
      holdTop: holdTop,
    );
  }

  void _runHoldTopCut() {
    _drive = null;
    _settle.value = 0;
    final token = ++_revealToken;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || token != _revealToken || !_holdTop) return;
      _drive = _measureDrive();
      _settle.value = 1;
    });
  }

  ({double from, double full, bool between})? _collapseSize(double sign) {
    final beat = _collapsing;
    if (beat == null || beat == _focusIndex) return null;
    final row = _rowContext(beat);
    if (row == null) return null;
    final size = ThreadSettleSize.measurementOf(row);
    if (size == null) return null;
    final between = sign > 0
        ? _anchorIndex <= beat && beat < _focusIndex
        : _focusIndex < beat && beat < _anchorIndex;
    return (from: size.from ?? size.full, full: size.full, between: between);
  }

  double? _fullHeight(int? beat) {
    if (beat == null) return null;
    final row = _rowContext(beat);
    if (row == null) return null;
    return ThreadSettleSize.measurementOf(row)?.full;
  }

  BuildContext? _rowContext(int beat) {
    if (beat < 0 || beat >= _beats.length) return null;
    final row = _built[_rows.rowOfBeat(beat)];
    if (row == null || !row.mounted) return null;
    return row;
  }

  void _onSettleDone(AnimationStatus status) {
    if (status != AnimationStatus.completed || !mounted) return;
    final driven = _drive != null;
    final pending =
        _focusFrom != null || _collapsing != null || _collapsingFrom != null;
    _drive = null;
    _settleCurve = Curves.easeOut;
    final held =
        _collapsing != null || _collapsingFrom != null || _focusFrom != null;
    final idle = driven && _atRest;
    if (held || idle) {
      setState(() {
        _collapsing = null;
        _collapsingFrom = null;
        _focusFrom = null;
        if (idle && _beats.isNotEmpty && !_heldWidth && !_holdTop) {
          _reanchorAtRest(target: _beats[_indexOfFocus()]);
        }
      });
    }
    if (!driven && pending) _revealAfterFrame();
    _releaseHeldWidth();
    _releaseLivePin();
  }

  void _stopSettleForDrag() {
    _drive = null;
    if (_settle.isAnimating) _settle.stop();
    _revealing = false;
  }

  void _clearSettle() {
    _drive = null;
    _revealToken += 1;
    _collapsing = null;
    _collapsingFrom = null;
    _focusFrom = null;
    if (_settle.isAnimating) _settle.stop();
    if (_settle.value != 1) _settle.value = 1;
  }

  Widget _tile(
    ThreadBeat beat,
    int index,
    double columnWidth, {
    required bool phone,
    required bool bandOnLeft,
  }) {
    final focused = index == _focusIndex;
    return ThreadBeatTile(
      beat: beat,
      phone: phone,
      bandOnLeft: bandOnLeft,
      columnWidth: columnWidth,
      areaHeight: _threadHeight,
      focusStoryId: _focusId,
      distance: (index - _focusIndex).abs(),
      highlightDistance: (index - _highlightIndex).abs(),
      ringToken: widget.ringToken,
      filter: widget.filter,
      photos: widget.photos,
      cache: widget.photoCache,
      onBeat: widget.onBeat == null
          ? null
          : ({required bool focused}) => _routeBeat(beat, focused: focused),
      onCard: widget.onCard == null ? null : () => widget.onCard!(beat),
      onOpen: focused ? widget.onOpen : null,
      onMore: focused && widget.onMore != null
          ? () => widget.onMore!(beat)
          : null,
    );
  }
}

class _ThreadScroll extends CustomScrollView {
  const _ThreadScroll({
    required ScrollController super.controller,
    required super.center,
    required super.anchor,
    required super.slivers,
    required this.onDensityDelta,
    required this.now,
  });

  final ValueChanged<int>? onDensityDelta;
  final Duration Function()? now;

  @override
  Widget buildViewport(
    BuildContext context,
    ViewportOffset offset,
    AxisDirection axisDirection,
    List<Widget> slivers,
  ) {
    return ThreadPointerHandler(
      onDensityDelta: onDensityDelta,
      now: now,
      child: super.buildViewport(context, offset, axisDirection, slivers),
    );
  }
}

class _FocusAnnouncement extends StatelessWidget {
  const _FocusAnnouncement(this.label, {super.key});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      label: label,
      child: const SizedBox.shrink(),
    );
  }
}

double _nonNegative(double value) => value < 0 ? 0 : value;

bool _tileOnLeft(int index, {required bool phone}) => !phone && index.isEven;

List<int> _sideRanksOf(List<ThreadBeat> beats) {
  final order = List<int>.generate(beats.length, (index) => index)
    ..sort((a, b) {
      final byAge = _beatSortKey(beats[a]).compareTo(_beatSortKey(beats[b]));
      return byAge != 0 ? byAge : a.compareTo(b);
    });
  final ranks = List<int>.filled(beats.length, 0);
  for (var rank = 0; rank < order.length; rank++) {
    ranks[order[rank]] = rank;
  }
  return ranks;
}

int _beatSortKey(ThreadBeat beat) {
  return switch (beat) {
    DecadeBeat(:final decadeStart) => decadeStart,
    YearBeat(:final year) => year,
    StoryBeat(:final story) => story.publishedStart.millisecondsSinceEpoch,
  };
}

class _BeatMarkerLayer extends StatelessWidget {
  const _BeatMarkerLayer({
    required this.beat,
    required this.rowIndex,
    required this.phone,
    required this.centreRead,
    required this.contentOnLeft,
    required this.focused,
    required this.highlighted,
    required this.matches,
    required this.density,
    required this.bandRepaint,
    required this.child,
    this.onBeat,
  });

  final ThreadBeat beat;
  final int rowIndex;
  final bool phone;
  final bool centreRead;
  final bool contentOnLeft;
  final bool focused;
  final bool highlighted;
  final bool matches;
  final FamilyThreadDensity density;
  final ThreadBandRepaint bandRepaint;
  final Widget child;
  final void Function(ThreadBeat beat, {required bool focused})? onBeat;

  @override
  Widget build(BuildContext context) {
    final marker = _marker();
    if (marker == null) return child;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        child,
        Positioned.fill(
          child: ListenableBuilder(
            listenable: bandRepaint,
            builder: (context, _) => LayoutBuilder(builder: _markerOverlay),
          ),
        ),
      ],
    );
  }

  Widget _markerOverlay(BuildContext context, BoxConstraints constraints) {
    final marker = _marker();
    if (marker == null) return const SizedBox.shrink();
    final liveY = centreRead
        ? threadExpandedChipRoom -
              threadFocusedChipGap -
              YearChip.focusedHeight / 2
        : constraints.maxHeight / 2;
    final spineCenter = phone
        ? _phoneLeadWidth + threadBandLaneSingle / 2
        : constraints.maxWidth / 2;
    final x = threadSpineXAt(
      repaint: bandRepaint,
      rowIndex: rowIndex,
      liveYInRow: liveY,
      spineCenterX: spineCenter,
      singleSide: phone,
    );
    return Stack(
      clipBehavior: Clip.none,
      children: [
        if (_drawConnector)
          _connector(x: x, liveY: liveY, spineCenter: spineCenter),
        Positioned(
          left: x,
          top: liveY,
          child: FractionalTranslation(
            translation: const Offset(-0.5, -0.5),
            child: marker,
          ),
        ),
      ],
    );
  }

  bool get _drawConnector {
    if (centreRead) return false;
    return density == FamilyThreadDensity.browse ||
        density == FamilyThreadDensity.read;
  }

  Widget _connector({
    required double x,
    required double liveY,
    required double spineCenter,
  }) {
    final span = _connectorSpan(x: x, spineCenter: spineCenter);
    return Positioned(
      left: span.left,
      top: liveY - 0.5,
      child: ChipConnector(width: span.width, focused: highlighted && matches),
    );
  }

  ({double left, double width}) _connectorSpan({
    required double x,
    required double spineCenter,
  }) {
    if (phone) {
      return (left: x, width: _nonNegative(threadContentLead - x));
    }
    final reach = threadBandLane / 2 + threadSideGap;
    if (contentOnLeft) {
      final inner = spineCenter - reach;
      return (left: inner, width: _nonNegative(x - inner));
    }
    final inner = spineCenter + reach;
    return (left: x, width: _nonNegative(inner - x));
  }

  Widget? _marker() {
    final tap = !matches || onBeat == null
        ? null
        : () => onBeat!(beat, focused: focused);
    return switch (density) {
      FamilyThreadDensity.overview => switch (beat) {
        DecadeBeat() =>
          matches ? BeatNode(focused: highlighted, onTap: tap) : null,
        YearBeat() || StoryBeat() => null,
      },
      FamilyThreadDensity.browse || FamilyThreadDensity.read => switch (beat) {
        YearBeat(:final year) => YearChip(
          year: year,
          focused: highlighted && matches,
          onTap: tap,
        ),
        StoryBeat(:final story) => YearChip(
          year: story.publishedStart.year,
          focused: highlighted && matches,
          onTap: tap,
        ),
        DecadeBeat() => null,
      },
    };
  }
}

class _CentredReadRow extends StatelessWidget {
  const _CentredReadRow({required this.tile, required this.band});

  final Widget tile;
  final Widget band;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Stack(
            alignment: Alignment.center,
            children: [
              Positioned(top: 0, bottom: 0, child: band),
              tile,
            ],
          ),
        ),
      ],
    );
  }
}

class _BeatRow extends StatelessWidget {
  const _BeatRow({
    required this.phone,
    required this.index,
    required this.tile,
    required this.band,
    required this.tail,
  });

  final bool phone;
  final int index;
  final Widget tile;
  final Widget band;
  final double tail;

  @override
  Widget build(BuildContext context) {
    return phone ? _phoneRow() : _wideRow();
  }

  Widget _phoneRow() {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(width: _phoneLeadWidth),
          band,
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(left: _phoneContentInset, right: tail),
              child: tile,
            ),
          ),
        ],
      ),
    );
  }

  Widget _wideRow() {
    final onLeft = _tileOnLeft(index, phone: false);
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(width: threadOuterMargin),
          Expanded(child: _wideSlot(onLeft, Alignment.centerRight)),
          const SizedBox(width: threadSideGap),
          band,
          const SizedBox(width: threadSideGap),
          Expanded(child: _wideSlot(!onLeft, Alignment.centerLeft)),
          const SizedBox(width: threadOuterMargin),
        ],
      ),
    );
  }

  Widget _wideSlot(bool show, Alignment alignment) {
    if (!show) return const SizedBox.shrink();
    return Align(alignment: alignment, child: tile);
  }
}

class _LandmarkRow extends StatelessWidget {
  const _LandmarkRow({
    super.key,
    required this.decade,
    required this.phone,
    required this.contentOnLeft,
    required this.band,
  });

  final int decade;
  final bool phone;
  final bool contentOnLeft;
  final Widget band;

  @override
  Widget build(BuildContext context) {
    final label = _LandmarkLabel(decade);
    final leading = phone
        ? const SizedBox(width: _phoneLeadWidth)
        : Expanded(
            child: contentOnLeft
                ? const SizedBox.shrink()
                : Align(alignment: Alignment.centerRight, child: label),
          );
    final trailing = phone
        ? Expanded(
            child: Padding(
              padding: const EdgeInsets.only(left: _phoneContentInset),
              child: Align(alignment: Alignment.centerLeft, child: label),
            ),
          )
        : Expanded(
            child: contentOnLeft
                ? Align(alignment: Alignment.centerLeft, child: label)
                : const SizedBox.shrink(),
          );
    return SizedBox(
      height: threadLandmarkRowExtent,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [leading, band, trailing],
      ),
    );
  }
}

class _LandmarkLabel extends StatelessWidget {
  const _LandmarkLabel(this.decade);

  final int decade;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Text(
        '${decade}s',
        maxLines: 1,
        style: GoogleFonts.newsreader(
          fontSize: threadLandmarkFont,
          fontStyle: FontStyle.italic,
          height: 1,
          color: albumInkDim,
        ),
      ),
    );
  }
}

class _SettleDrive {
  _SettleDrive({
    required this.p0,
    required this.dy0,
    required this.sign,
    required this.fromT,
    required this.fromC,
    required this.cBetween,
    required this.fullT,
    required this.fullC,
    this.holdTop = false,
  });

  double p0;
  late double d = _deltaFor(fullT, fullC);
  final double dy0;
  final double sign;
  final double fromT;
  final double? fromC;
  final bool cBetween;
  double fullT;
  double? fullC;
  final bool holdTop;

  double _deltaFor(double fullT, double? fullC) {
    if (holdTop) {
      var delta = dy0;
      final from = fromC;
      if (cBetween && fullC != null && from != null) {
        delta += sign * (fullC - from);
      }
      if (sign < 0) delta -= fullT - fromT;
      return delta;
    }
    var delta = dy0 + sign * (fullT - fromT) / 2;
    final from = fromC;
    if (cBetween && fullC != null && from != null) {
      delta += sign * (fullC - from);
    }
    return delta;
  }

  void retarget(double? nextT, double? nextC, double u) {
    if (nextT == null) return;
    final fullC = nextC ?? this.fullC;
    final previous = this.fullC;
    final sameC = fullC == null
        ? previous == null
        : previous != null && (fullC - previous).abs() < threadPixelEpsilon;
    if ((nextT - fullT).abs() < threadPixelEpsilon && sameC) return;
    final nextD = _deltaFor(nextT, fullC);
    final current = p0 + d * u;
    final end = p0 + nextD;
    fullT = nextT;
    this.fullC = fullC;
    if ((1 - u).abs() < _settleEdgeSlack) {
      d = nextD;
      return;
    }
    final slope = (end - current) / (1 - u);
    p0 = end - slope;
    d = slope;
  }
}

bool _pointerDrag(ScrollNotification notification) {
  return switch (notification) {
    ScrollStartNotification(:final dragDetails) => dragDetails != null,
    ScrollUpdateNotification(:final dragDetails) => dragDetails != null,
    ScrollEndNotification(:final dragDetails) => dragDetails != null,
    _ => false,
  };
}

String? _newestId(List<Story> stories) {
  if (stories.isEmpty) return null;
  return stories.last.id;
}

String _beatId(ThreadBeat beat) {
  return switch (beat) {
    DecadeBeat(:final decadeStart) => 'd$decadeStart',
    YearBeat(:final year) => 'y$year',
    StoryBeat(:final story) => story.id,
  };
}
