import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/router/app_router.dart';
import '../../core/theme/album_header.dart';
import '../../core/theme/album_theme.dart';
import '../../data/current_session.dart';
import '../../data/families_api.dart';
import '../../data/family_selection.dart';
import '../../data/family_thread_density.dart';
import '../../data/family_thread_open_state.dart';
import '../../data/family_thread_open_state_store.dart';
import '../../data/gateway_read.dart';
import '../../data/manage_families_api.dart';
import '../../data/people_api.dart';
import '../../data/photos_api.dart';
import '../../data/stories_api.dart';
import '../../data/timeline_live.dart';
import '../family/start_timeline_dialog.dart';
import 'origin_banner.dart';
import 'density_control.dart';
import 'family_thread_copy.dart';
import 'filter_button.dart';
import 'filter_drawer.dart';
import 'filter_panel.dart';
import 'filter_section_arrow.dart';
import 'filter_pills.dart';
import 'insert_published_origin.dart';
import 'thread_beat.dart';
import 'thread_filter.dart';
import 'thread_focus.dart';
import 'thread_photo_cache.dart';
import 'thread_skeleton.dart';
import 'thread_row_metrics.dart';
import 'thread_view.dart' show ThreadView, threadPhoneBreakpoint;
import 'time_scrubber.dart';

const _drawerHeightFactor = 0.75;

class FamilyThreadPage extends StatefulWidget {
  const FamilyThreadPage({
    super.key,
    this.storiesApi,
    this.photosApi,
    this.photoCache,
    this.familiesApi,
    this.peopleApi,
    this.manageApi,
    this.currentUserId,
    this.openStateStore,
    this.now,
    this.initialFilter = ThreadFilter.cleared,
    this.initialDensity,
    required this.live,
  });

  final StoriesGateway? storiesApi;
  final PhotosGateway? photosApi;
  final ThreadPhotoCache? photoCache;

  final FamiliesGateway? familiesApi;
  final PeopleGateway? peopleApi;
  final ManageFamiliesGateway? manageApi;

  /// Signed-in user. Widget tests pass this because [CurrentSession] is null
  /// before Supabase starts. Null means [CurrentSession.userId].
  final String? Function()? currentUserId;

  /// Last density and story for this family. Null uses the device store.
  final FamilyThreadOpenStateStore? openStateStore;

  /// Gap and cooldown clock. Null uses a stopwatch inside the thread.
  final Duration Function()? now;

  /// Filters shown on open. Defaults to cleared. Storage does not restore them.
  final ThreadFilter initialFilter;

  /// Density for this open. Null restores the saved density, or Browse.
  final FamilyThreadDensity? initialDensity;

  /// Realtime signal. This page disposes [live] from [State.dispose] after it
  /// has subscribed.
  final TimelineLive live;

  @override
  State<FamilyThreadPage> createState() => _FamilyThreadPageState();
}

class _FamilyThreadPageState extends State<FamilyThreadPage> {
  StoriesGateway? _ownedStories;
  PhotosGateway? _ownedPhotos;
  late final ThreadPhotoCache _photoCache;
  FamiliesGateway? _ownedFamilies;
  FamilyThreadOpenStateStore? _ownedStore;
  TimelineLive? _subscribed;
  GoRouter? _router;
  var _originQueryHandled = false;
  var _loading = true;
  var _failed = false;
  var _ready = false;
  var _onRoute = false;
  var _announce = false;
  var _member = false;
  var _originBannerHidden = false;
  var _ticket = 0;
  var _ringToken = 0;
  var _focusRequest = 0;
  var _scrubberJump = 0;
  var _density = FamilyThreadDensity.browse;
  var _filter = ThreadFilter.cleared;
  var _panelOpen = true;
  var _drawerOpen = false;
  final _sectionArrowFocus = FocusNode();
  String? _familyId;
  String? _originId;
  String? _focusId;
  String? _scrubId;
  String? _highlightPreviewId;
  String? _restStoryId;
  String? _filterPromotedFocusId;
  DateTime? _focusStart;
  var _familyName = FamilyThreadCopy.fallbackFamily;
  List<MemberFamily> _families = const [];
  List<Story> _stories = const [];
  List<TreeFamily> _tree = const [];
  List<StewardFamily> _stewarded = const [];
  FamilyThreadDensity? _pendingDensity;

  StoriesGateway get _storiesApi =>
      widget.storiesApi ?? (_ownedStories ??= StoriesApi());

  PhotosGateway _photos() => widget.photosApi ?? (_ownedPhotos ??= PhotosApi());

  FamiliesGateway get _familiesApi =>
      widget.familiesApi ?? (_ownedFamilies ??= FamiliesApi());

  FamilyThreadOpenStateStore get _store {
    return widget.openStateStore ??
        (_ownedStore ??= FamilyThreadOpenStateStore(
          currentUserId: () => _sessionUserId,
        ));
  }

  @override
  void initState() {
    super.initState();
    _photoCache = widget.photoCache ?? ThreadPhotoCache();
    _filter = widget.initialFilter;
    _pendingDensity = widget.initialDensity;
    _load();
  }

  @override
  void didUpdateWidget(FamilyThreadPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    final next = widget.initialDensity;
    if (next == null) return;
    if (!_ready) {
      _pendingDensity = next;
      return;
    }
    if (next == _density) return;
    setState(() {
      _density = next;
      _announce = true;
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final router = GoRouter.maybeOf(context);
    if (!identical(router, _router)) _router = router;
    final current = ModalRoute.of(context)?.isCurrent ?? false;
    final returned = _ready && current && !_onRoute;
    _onRoute = current;
    if (!returned) return;
    _focusRequest += 1;
    _ringToken += 1;
    _reloadStories();
  }

  @override
  void dispose() {
    _photoCache.clear();
    _subscribed?.dispose();
    _sectionArrowFocus.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final ticket = ++_ticket;
    try {
      final opened = await guardRead(_opened);
      if (!mounted || ticket != _ticket) return;
      final member = _inMine(opened.mine, opened.id);
      final storiesFuture = guardRead(
        () => _storiesFor(opened.id, opened.originId),
      );
      final savedFuture = _savedOrForget(opened.id, member);
      final stories = await storiesFuture;
      final saved = await savedFuture;
      if (!mounted || ticket != _ticket) return;
      _show(opened, stories, saved, member);
      _watch(opened.id);
      await _maybeOpenNewTimelineOrigin();
    } on GatewayReadException {
      if (!mounted || ticket != _ticket) return;
      _fail();
    }
  }

  Future<void> _reloadStories() async {
    final familyId = _familyId;
    if (familyId == null || !_ready) return;
    final ticket = ++_ticket;
    try {
      final stories = await guardRead(() => _storiesFor(familyId, _originId));
      if (!mounted || ticket != _ticket) return;
      setState(() => _applyStories(stories));
    } on GatewayReadException {
      if (!mounted || ticket != _ticket) return;
    }
  }

  void _show(
    _Opened opened,
    List<Story> stories,
    FamilyThreadOpenState? saved,
    bool member,
  ) {
    final focus = _focusOf(stories, saved?.storyId, null);
    setState(() {
      _familyId = opened.id;
      _originId = opened.originId;
      _familyName = opened.name;
      _families = opened.mine;
      _tree = opened.tree;
      _stewarded = opened.stewarded;
      _loading = false;
      _failed = false;
      _ready = true;
      _member = member;
      final initial = _pendingDensity;
      _pendingDensity = null;
      _density = initial ?? saved?.density ?? FamilyThreadDensity.browse;
      _stories = stories;
      _focusId = focus.id;
      _focusStart = focus.start;
      _highlightPreviewId = null;
      _restStoryId = null;
      _announce = false;
    });
  }

  void _applyStories(List<Story> stories) {
    _stories = stories;
    final focus = _focusOf(stories, _restStoryId ?? _focusId, _focusStart);
    _focusId = focus.id;
    _focusStart = focus.start;
    _scrubId = _presentStory(_scrubId, stories);
    _highlightPreviewId = _presentStory(_highlightPreviewId, stories);
    _restStoryId = _presentStory(_restStoryId, stories);
  }

  void _watch(String? familyId) {
    if (familyId == null) return;
    final live = _subscribed ??= widget.live;
    live.watch(familyId: familyId, onChange: _onLive);
  }

  void _onLive() {
    if (!mounted) return;
    _reloadStories();
  }

  void _fail() {
    setState(() {
      _loading = false;
      _failed = true;
    });
  }

  void _promoteRestedToFocus() {
    final rested = _restStoryId ?? _highlightPreviewId;
    if (rested != null) {
      _focusId = rested;
    }
    _restStoryId = null;
    _highlightPreviewId = null;
  }

  void _setDensity(FamilyThreadDensity density) {
    if (density == _density) return;
    setState(() {
      _promoteRestedToFocus();
      _density = density;
      _announce = true;
    });
    _persist();
  }

  void _nudgeDensity(int delta) {
    final next = _density.index + delta;
    if (next < 0 || next >= FamilyThreadDensity.values.length) return;
    _setDensity(FamilyThreadDensity.values[next]);
  }

  String? get _sessionUserId {
    final currentUserId = widget.currentUserId;
    if (currentUserId != null) return currentUserId();
    return CurrentSession.userId;
  }

  bool get _canStartTimeline => _familyId != null && _member;

  List<Story> get _parentStories {
    final id = _familyId;
    if (id == null) return const [];
    return [
      for (final story in _stories)
        if (story.familyId == id && story.status == StoryStatus.published)
          story,
    ];
  }

  MemberFamily? get _currentFamily {
    final id = _familyId;
    for (final family in _families) {
      if (family.id == id) return family;
    }
    for (final family in _tree) {
      if (family.id == id) {
        return MemberFamily(
          id: family.id,
          name: family.name,
          createdAt: DateTime.utc(2020),
          parentFamilyId: family.parentFamilyId,
        );
      }
    }
    return _families.isEmpty ? null : _families.first;
  }

  Future<void> _startTimeline({Story? origin, bool allowChange = true}) async {
    final parent = _currentFamily;
    final userId = _sessionUserId;
    if (parent == null || userId == null) return;
    final manage = widget.manageApi ?? ManageFamiliesApi();
    final people = widget.peopleApi ?? PeopleApi();
    final created = await showStartTimelineDialog(
      context,
      parentId: parent.id,
      parentName: parent.name,
      stories: _parentStories,
      familiesApi: _familiesApi,
      peopleApi: people,
      manageApi: manage,
      currentUserId: userId,
      origin: origin,
      allowChange: allowChange,
      onWriteStory: () {
        GoRouter.of(context)
            .push('${AppRoutes.newStory}?newTimelineFrom=${parent.id}');
      },
    );
    if (created == null || !mounted) return;
    await _load();
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('${created.name} timeline created')));
  }

  Future<void> _maybeOpenNewTimelineOrigin() async {
    if (_originQueryHandled || !mounted) return;
    final router = _router;
    if (router == null) return;
    final uri = router.routerDelegate.currentConfiguration.uri;
    final storyId = uri.queryParameters['newTimelineOrigin'];
    if (storyId == null || storyId.isEmpty) return;
    _originQueryHandled = true;
    Story? origin;
    for (final story in _stories) {
      if (story.id == storyId) origin = story;
    }
    if (origin != null) {
      await _startTimeline(origin: origin, allowChange: true);
    }
    if (!mounted) return;
    final path = router.routerDelegate.currentConfiguration.uri.path;
    if (path == AppRoutes.timeline) {
      router.go(path);
    }
  }

  Future<String?> _shownFamilyId(List<MemberFamily> mine) async {
    final userId = _sessionUserId;
    if (userId != null) {
      return resolveShownFamilyId(
        families: _familiesApi,
        userId: userId,
        remembered: FamilySelection.id,
        memberships: mine,
      );
    }
    // Widget tests sign in through AuthRefresh with no Supabase user.
    final remembered = FamilySelection.id;
    if (remembered != null && _inMine(mine, remembered)) return remembered;
    if (mine.isEmpty) return null;
    return mine.first.id;
  }

  Future<_Opened> _opened() async {
    final mine = await _familiesApi.listMine();
    FamilyMembership.remember([for (final row in mine) row.id]);
    final id = await _shownFamilyId(mine);
    final stewarded = await _familiesApi.listStewarded();
    final tree = id == null
        ? const <TreeFamily>[]
        : await _familiesApi.listFamilyTree(id);
    return (
      id: id,
      name: _nameFor(id, mine, tree),
      mine: mine,
      originId: _originOf(tree, id),
      tree: tree,
      stewarded: stewarded,
    );
  }

  Future<List<Story>> _storiesFor(String? familyId, String? originId) async {
    if (familyId == null) return const [];
    final rows = await _storiesApi.listPublished(familyId);
    final merged = _published(rows);
    if (originId != null && !merged.any((story) => story.id == originId)) {
      final origin = await _storiesApi.getPublished(originId);
      if (origin != null && origin.status == StoryStatus.published) {
        return insertPublishedOrigin(merged, origin);
      }
    }
    return merged;
  }

  void _retry() {
    setState(() {
      _loading = true;
      _failed = false;
    });
    _load();
  }

  @override
  Widget build(BuildContext context) {
    return Title(
      title: FamilyThreadCopy.screenTitle,
      color: albumInk,
      child: Scaffold(
        backgroundColor: albumParchment,
        appBar: _ThreadBar(
          familyName: _familyName,
          families: _families,
          familyId: _familyId,
          onFamilySelected: _selectFamily,
          onStartTimeline: _canStartTimeline ? _startTimeline : null,
        ),
        body: _body(),
      ),
    );
  }

  Widget _body() {
    if (_failed) return _LoadError(onRetry: _retry);
    final body = !_loading && _stories.isEmpty
        ? const _EmptyFamily()
        : LayoutBuilder(builder: (context, constraints) => _frame(constraints));
    if (!_showOriginBanner) return body;
    return Column(
      children: [
        _originBanner(),
        Expanded(child: body),
      ],
    );
  }

  Widget _originBanner() {
    return OriginBanner(
      familyName: _openTree?.name ?? _familyName,
      parentName: _originParentName,
      onChoose: () {
        final parentId = _openTree?.parentFamilyId;
        if (parentId != null) _selectFamily(parentId);
      },
      onClose: () => setState(() => _originBannerHidden = true),
    );
  }

  TreeFamily? get _openTree {
    final id = _familyId;
    if (id == null) return null;
    for (final row in _tree) {
      if (row.id == id) return row;
    }
    return null;
  }

  bool get _showOriginBanner {
    if (_originBannerHidden || _loading) return false;
    final open = _openTree;
    if (open == null || open.originStoryId != null) return false;
    final steward = _stewarded.any(
      (row) =>
          row.id == open.id &&
          row.deletedAt == null &&
          (row.role == 'owner' || row.role == 'co_owner'),
    );
    if (!steward) return false;
    if (open.parentFamilyId != null) return true;
    return _stories.any((story) => story.familyId == open.id);
  }

  String? get _originParentName {
    final parentId = _openTree?.parentFamilyId;
    if (parentId == null) return null;
    for (final row in _tree) {
      if (row.id == parentId) return row.name;
    }
    return null;
  }

  Widget _frame(BoxConstraints constraints) {
    final wide = constraints.maxWidth >= threadPhoneBreakpoint;
    final sidebar = constraints.maxWidth >= threadSidebarBreakpoint;
    final drawer = !sidebar && _drawerOpen;
    // Only the LayoutBuilder knows the width, so the reset is scheduled from build.
    _scheduleDrawerReset(sidebar);
    final frame = Stack(
      children: [
        ExcludeFocus(
          excluding: drawer,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (sidebar)
                FocusTraversalOrder(
                  order: const NumericFocusOrder(3),
                  child: FocusTraversalGroup(
                    policy: WidgetOrderTraversalPolicy(),
                    child: _sidebar(),
                  ),
                ),
              Expanded(child: _loadedColumn(sidebar, wide: wide)),
            ],
          ),
        ),
        if (drawer) _drawer(constraints.maxWidth),
      ],
    );
    if (!wide) return frame;
    return FocusTraversalGroup(policy: OrderedTraversalPolicy(), child: frame);
  }

  void _scheduleDrawerReset(bool sidebar) {
    if (!sidebar || !_drawerOpen) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_drawerOpen) return;
      setState(() => _drawerOpen = false);
    });
  }

  Widget _loadedColumn(bool sidebar, {required bool wide}) {
    final column = Column(
      children: [
        FocusTraversalOrder(
          order: const NumericFocusOrder(1),
          child: _toolbar(sidebar, wide: wide),
        ),
        if (_filter.isActive) _pills(sidebar),
        if (_announce) _DensityAnnouncement(density: _density),
        Expanded(
          child: FocusTraversalOrder(
            order: const NumericFocusOrder(4),
            child: ClipRect(
              key: const Key('thread-viewport'),
              child: _thread(),
            ),
          ),
        ),
        if (!wide) _scrubber(vertical: false),
      ],
    );
    if (!wide) return column;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(child: column),
        _scrubber(vertical: true),
      ],
    );
  }

  Widget _scrubber({required bool vertical}) {
    if (!_loading && _stories.isEmpty) return const SizedBox.shrink();
    final scrubber = TimeScrubber(
      key: const Key('time-scrubber'),
      stories: _loading ? const [] : _stories,
      filter: _filter,
      focusStoryId: _loading
          ? null
          : (_scrubId ?? _highlightPreviewId ?? _focusId),
      vertical: vertical,
      loading: _loading,
      onPreview: _previewScrub,
      onCommit: _commitScrub,
    );
    if (vertical) {
      return SizedBox(width: threadScrubberExtent, child: scrubber);
    }
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom),
      child: SizedBox(height: threadScrubberExtent, child: scrubber),
    );
  }

  void _previewScrub(String? storyId) {
    if (!mounted) return;
    if (storyId == null) {
      if (_scrubId == null) return;
      setState(() => _scrubId = null);
      return;
    }
    if (storyId == (_scrubId ?? _focusId)) return;
    setState(() => _scrubId = storyId);
  }

  void _commitScrub(String storyId) {
    final focus = _focusOf(_stories, storyId, null);
    final changed = focus.id != null && focus.id != _focusId;
    setState(() {
      _scrubId = null;
      _highlightPreviewId = null;
      _restStoryId = null;
      _scrubberJump += 1;
      if (!changed) return;
      _focusId = focus.id;
      _focusStart = focus.start;
    });
    if (changed) _persist();
  }

  Widget _toolbar(bool sidebar, {required bool wide}) {
    return _ThreadToolbar(
      wide: wide,
      density: _density,
      enabled: !_loading,
      onDensity: _setDensity,
      activeCount: _filter.activeCount,
      filtersExpanded: _drawerOpen,
      countLabel: _countLabel(wide, sidebarOpen: sidebar && _panelOpen),
      onFilters: sidebar ? null : () => setState(() => _drawerOpen = true),
    );
  }

  void _toggleSection() {
    setState(() => _panelOpen = !_panelOpen);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _sectionArrowFocus.requestFocus();
    });
  }

  Widget _sidebar() {
    return SizedBox(
      key: const Key('filter-panel'),
      width: _panelOpen ? threadSidebarWidth : threadSidebarCollapsedWidth,
      child: DecoratedBox(
        decoration: const BoxDecoration(
          color: albumParchment,
          border: Border(right: BorderSide(color: albumPillBorder)),
        ),
        child: _panelOpen
            ? _panel(leading: _sectionArrowLeading(), countLabel: _matchCount())
            : _collapsedStrip(),
      ),
    );
  }

  Widget _sectionArrowLeading() {
    return FilterSectionArrow(
      expanded: _panelOpen,
      focusNode: _sectionArrowFocus,
      onPressed: _toggleSection,
    );
  }

  Widget _collapsedStrip() {
    return Align(
      alignment: Alignment.topLeft,
      child: Padding(
        padding: const EdgeInsets.only(
          left: threadSidebarArrowLeft,
          top: threadSidebarArrowTop,
        ),
        child: _sectionArrowLeading(),
      ),
    );
  }

  Widget _drawer(double width) {
    final count = _filter.countStories(_stories);
    return FilterDrawer(
      key: const Key('filter-drawer'),
      matched: count.n,
      heightFactor: _drawerHeightFactor,
      onClose: _closeDrawer,
      onClear: _clearFilters,
      child: _panel(
        countLabel: width < threadPhoneBreakpoint ? _matchCount(count) : null,
        onClose: _closeDrawer,
      ),
    );
  }

  void _closeDrawer() => setState(() => _drawerOpen = false);

  void _clearFilters() => _setFilter(ThreadFilter.cleared);

  FilterPanel _panel({
    String? countLabel,
    VoidCallback? onClose,
    Widget? leading,
  }) {
    return FilterPanel(
      filter: _filter,
      stories: _stories,
      personLabels: _personLabels(_stories),
      placeLabels: _placeLabels(_stories),
      countLabel: countLabel,
      onClose: onClose,
      leading: leading,
      onChanged: _setFilter,
    );
  }

  Widget _pills(bool sidebar) {
    final pills = FilterPills(
      key: const Key('active-filter-pills'),
      filter: _filter,
      personLabels: _personLabels(_stories),
      placeLabels: _placeLabels(_stories),
      onChanged: _setFilter,
      horizontalPadding: sidebar ? 24 : 8,
    );
    if (!sidebar) return pills;
    return Align(alignment: Alignment.centerLeft, child: pills);
  }

  void _setFilter(ThreadFilter next) {
    setState(() {
      String? lock;
      if (next.isActive) {
        final before = _focusId;
        _promoteRestedToFocus();
        if (_focusId != before) {
          lock = _focusId;
        }
      }
      _filterPromotedFocusId = lock;
      _filter = next;
      _scrubId = null;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() => _filterPromotedFocusId = null);
      });
    });
  }

  String? _countLabel(bool wide, {required bool sidebarOpen}) {
    if (!wide || sidebarOpen) return null;
    return _matchCount();
  }

  String? _matchCount([({int n, int total})? count]) {
    if (_loading || _stories.isEmpty) return null;
    final matched = count ?? _filter.countStories(_stories);
    return FamilyThreadCopy.filterCount(matched.n, matched.total);
  }

  Widget _thread() {
    if (_loading) return const ThreadSkeleton();
    return FocusTraversalGroup(
      policy: WidgetOrderTraversalPolicy(),
      child: ThreadView(
        key: const Key('family-thread-loaded'),
        stories: _stories,
        density: _density,
        focusStoryId: _scrubId ?? _focusId,
        onFocusChanged: _focusStory,
        onHighlightChanged: _previewHighlight,
        onRestPersist: _persistRest,
        onDensityDelta: _nudgeDensity,
        now: widget.now,
        ringToken: _ringToken,
        focusRequest: _focusRequest,
        scrubberJump: _scrubberJump,
        onBeat: _onBeat,
        onCard: _onCard,
        onOpen: () => _openReader(_focusId),
        onMore: _onMore,
        filter: _filter,
        onClearFilter: () => _setFilter(ThreadFilter.cleared),
        photos: _photos,
        photoCache: _photoCache,
        overviewFamilyName: _density == FamilyThreadDensity.overview
            ? _familyName
            : null,
      ),
    );
  }

  void _selectFamily(String id) {
    FamilySelection.remember(id);
    if (id == _familyId) return;
    setState(() {
      _loading = true;
      _failed = false;
      _ready = false;
      _filter = ThreadFilter.cleared;
      _scrubId = null;
      _highlightPreviewId = null;
      _restStoryId = null;
    });
    _load();
  }

  void _onBeat(ThreadBeat beat, {required bool focused}) {
    if (!focused) {
      _focusStory(
        ThreadFocus.representative(beat, previousFocusId: _focusId).id,
      );
      return;
    }
    switch (_density) {
      case FamilyThreadDensity.overview:
        _setDensity(FamilyThreadDensity.browse);
      case FamilyThreadDensity.browse:
        _setDensity(FamilyThreadDensity.read);
      case FamilyThreadDensity.read:
        _openReader(_focusId);
    }
  }

  void _onCard(ThreadBeat beat) => _openReader(_cardStory(beat, _focusId).id);

  void _onMore(ThreadBeat beat) {
    switch (beat) {
      case final YearBeat year:
        final card = ThreadFocus.browseCardStory(year, focusId: _focusId);
        final next = ThreadFocus.moreTarget(year, card);
        if (next == null) return;
        _focusStory(next.id);
        _setDensity(FamilyThreadDensity.read);
      case DecadeBeat() || StoryBeat():
        return;
    }
  }

  void _previewHighlight(String storyId) {
    if (!mounted || storyId == _highlightPreviewId) return;
    setState(() => _highlightPreviewId = storyId);
  }

  void _persistRest(String storyId) {
    final focus = _focusOf(_stories, storyId, null);
    if (focus.id == null) return;
    final lock = _filterPromotedFocusId;
    if (lock != null && focus.id != lock) return;
    _restStoryId = focus.id;
    _persist();
  }

  void _focusStory(String? storyId) {
    final focus = _focusOf(_stories, storyId, null);
    if (focus.id == null || focus.id == _focusId) return;
    final lock = _filterPromotedFocusId;
    if (lock != null && focus.id != lock) return;
    setState(() {
      _focusId = focus.id;
      _focusStart = focus.start;
      _highlightPreviewId = null;
      _restStoryId = null;
    });
    _persist();
  }

  void _openReader(String? storyId) {
    if (storyId == null) return;
    unawaited(context.push(AppRoutes.storyPath(storyId)));
  }

  void _persist() {
    final familyId = _familyId;
    final storyId = _restStoryId ?? _focusId;
    if (!_member || familyId == null || storyId == null) return;
    unawaited(
      _store.write(
        familyId: familyId,
        state: FamilyThreadOpenState(density: _density, storyId: storyId),
      ),
    );
  }

  Future<FamilyThreadOpenState?> _savedOrForget(String? id, bool member) async {
    if (id == null || !member) {
      if (id != null) await _store.remove(familyId: id);
      return null;
    }
    return _store.read(familyId: id);
  }
}

typedef _Opened = ({
  String? id,
  String name,
  List<MemberFamily> mine,
  String? originId,
  List<TreeFamily> tree,
  List<StewardFamily> stewarded,
});

String? _presentStory(String? storyId, List<Story> stories) {
  if (storyId == null) return null;
  for (final story in stories) {
    if (story.id == storyId) return storyId;
  }
  return null;
}

({String? id, DateTime? start}) _focusOf(
  List<Story> stories,
  String? focusId,
  DateTime? focusStart,
) {
  if (stories.isEmpty) return (id: null, start: null);
  final kept = focusId == null
      ? null
      : stories.where((story) => story.id == focusId).firstOrNull;
  final story =
      kept ??
      (focusStart == null
          ? null
          : ThreadFocus.nearestInTime(stories, focusStart)) ??
      stories.last;
  return (id: story.id, start: story.publishedStart);
}

String _nameFor(String? id, List<MemberFamily> mine, List<TreeFamily> tree) {
  if (id == null) return FamilyThreadCopy.fallbackFamily;
  for (final row in mine) {
    if (row.id == id) return row.name;
  }
  for (final row in tree) {
    if (row.id == id) return row.name;
  }
  return FamilyThreadCopy.fallbackFamily;
}

String? _originOf(List<TreeFamily> tree, String? id) {
  if (id == null) return null;
  for (final row in tree) {
    if (row.id == id) return row.originStoryId;
  }
  return null;
}

bool _inMine(List<MemberFamily> mine, String? id) {
  if (id == null) return false;
  for (final row in mine) {
    if (row.id == id) return true;
  }
  return false;
}

Story _cardStory(ThreadBeat beat, String? focusId) {
  return switch (beat) {
    StoryBeat(:final story) => story,
    YearBeat() => ThreadFocus.browseCardStory(beat, focusId: focusId),
    DecadeBeat() => ThreadFocus.representative(beat, previousFocusId: focusId),
  };
}

Map<String, String> _personLabels(List<Story> stories) {
  final labels = <String, String>{};
  for (final story in stories) {
    for (final person in story.people) {
      final name = person.name.trim();
      if (name.isEmpty) continue;
      labels.putIfAbsent(person.id, () => name);
    }
  }
  return labels;
}

Map<String, String> _placeLabels(List<Story> stories) {
  final labels = <String, String>{};
  for (final story in stories) {
    final id = story.placeId;
    final label = story.placeLabel?.trim();
    if (id == null || label == null || label.isEmpty) continue;
    labels.putIfAbsent(id, () => label);
  }
  return labels;
}

List<Story> _published(Iterable<Story> stories) {
  final rows = [
    for (final story in stories)
      if (story.status == StoryStatus.published) story,
  ];
  rows.sort(compareStories);
  return rows;
}

class _ThreadToolbar extends StatelessWidget {
  const _ThreadToolbar({
    required this.wide,
    required this.density,
    required this.enabled,
    required this.onDensity,
    required this.activeCount,
    required this.filtersExpanded,
    required this.countLabel,
    required this.onFilters,
  });

  final bool wide;
  final FamilyThreadDensity density;
  final bool enabled;
  final ValueChanged<FamilyThreadDensity> onDensity;
  final int activeCount;
  final bool filtersExpanded;
  final String? countLabel;
  final VoidCallback? onFilters;

  @override
  Widget build(BuildContext context) {
    return Padding(
      key: const Key('thread-toolbar'),
      padding: EdgeInsets.symmetric(horizontal: wide ? 24 : 16),
      child: wide ? _wideBar(context) : _phoneBar(context),
    );
  }

  Widget _wideBar(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final filters = onFilters == null
            ? null
            : FilterButton(
                activeCount: activeCount,
                expanded: filtersExpanded,
                onPressed: onFilters,
              );
        final densityControl = DensityControl(
          density: density,
          enabled: enabled,
          onChanged: onDensity,
        );
        final count = countLabel == null
            ? null
            : ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: constraints.maxWidth * 0.35,
                ),
                child: Text(
                  countLabel!,
                  overflow: TextOverflow.ellipsis,
                  maxLines: 1,
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    fontSize: 13,
                    fontWeight: FontWeight.w400,
                    color: albumInkDim,
                  ),
                ),
              );
        return ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 64),
          child: Row(
            children: [
              ?count,
              const SizedBox(width: 12),
              Expanded(
                child: Align(
                  alignment: Alignment.centerRight,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerRight,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        ?filters,
                        if (filters != null) const SizedBox(width: 8),
                        densityControl,
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _phoneBar(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final maxW = constraints.maxWidth;
        final scale = MediaQuery.textScalerOf(context).scale(1);
        final fill = activeCount >= 1 || scale > 1.15;
        final filters = FilterButton(
          activeCount: activeCount,
          expanded: filtersExpanded,
          onPressed: onFilters!,
        );
        final densityControl = DensityControl(
          density: density,
          enabled: enabled,
          onChanged: onDensity,
        );
        final densityChild = fill
            ? densityControl
            : ConstrainedBox(
                constraints: BoxConstraints(maxWidth: maxW),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: densityControl,
                ),
              );
        final densitySlot = SizedBox(
          key: const Key('toolbar-density-slot'),
          width: fill ? maxW : null,
          child: densityChild,
        );
        return ConstrainedBox(
          constraints: BoxConstraints(minHeight: 56, minWidth: maxW),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.spaceBetween,
            runAlignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [filters, densitySlot],
          ),
        );
      },
    );
  }
}

class _DensityAnnouncement extends StatelessWidget {
  const _DensityAnnouncement({required this.density});

  final FamilyThreadDensity density;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      label: FamilyThreadCopy.showingDensity(density),
      child: const SizedBox.shrink(),
    );
  }
}

class _ThreadBar extends StatelessWidget implements PreferredSizeWidget {
  const _ThreadBar({
    required this.familyName,
    required this.families,
    required this.familyId,
    required this.onFamilySelected,
    required this.onStartTimeline,
  });

  final String familyName;
  final List<MemberFamily> families;
  final String? familyId;
  final ValueChanged<String> onFamilySelected;
  final Future<void> Function()? onStartTimeline;

  @override
  Size get preferredSize => const Size.fromHeight(AlbumHeader.height);

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      explicitChildNodes: true,
      header: true,
      label: FamilyThreadCopy.screenTitle,
      child: AlbumHeader(
        page: AlbumHeaderPage.timeline,
        familyName: familyName,
        families: families,
        currentFamilyId: familyId,
        onFamilySelected: onFamilySelected,
        onStartTimeline: onStartTimeline,
      ),
    );
  }
}

class _LoadError extends StatelessWidget {
  const _LoadError({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(FamilyThreadCopy.loadError, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            TextButton(
              onPressed: onRetry,
              style: TextButton.styleFrom(foregroundColor: albumTerracotta),
              child: const Text(FamilyThreadCopy.retry),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyFamily extends StatelessWidget {
  const _EmptyFamily();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Padding(
        padding: EdgeInsets.all(24),
        child: Text(FamilyThreadCopy.emptyFamily, textAlign: TextAlign.center),
      ),
    );
  }
}
