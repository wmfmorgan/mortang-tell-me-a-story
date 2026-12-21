import 'dart:ui' show SemanticsAction;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:tell_me_a_story/core/theme/album_theme.dart';
import 'package:tell_me_a_story/data/families_api.dart';
import 'package:tell_me_a_story/data/family_selection.dart';
import 'package:tell_me_a_story/data/family_thread_density.dart';
import 'package:tell_me_a_story/data/family_thread_open_state.dart';
import 'package:tell_me_a_story/data/family_thread_open_state_store.dart';
import 'package:tell_me_a_story/data/stories_api.dart';
import 'package:tell_me_a_story/features/family_thread/decade_mosaic.dart';
import 'package:tell_me_a_story/features/family_thread/family_thread_page.dart';
import 'package:tell_me_a_story/features/family_thread/story_card.dart';
import 'package:tell_me_a_story/features/family_thread/thread_filter.dart';
import 'package:tell_me_a_story/features/family_thread/thread_row_metrics.dart';
import 'package:tell_me_a_story/features/family_thread/thread_view.dart';
import 'package:tell_me_a_story/features/family_thread/time_scrubber.dart';

import '../../support/family_thread_surface.dart';
import '../../support/quiet_gateways.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);
  tearDown(FamilySelection.clear);

  testWidgets('each decade tick appears once in order', (tester) async {
    await tester.pumpWidget(
      _scrubber(
        stories: [
          threadStory('a', 1952, 'A'),
          threadStory('b', 1958, 'B'),
          threadStory('c', 1964, 'C'),
          threadStory('d', 2021, 'D'),
        ],
        focusId: 'd',
      ),
    );

    expect(_tickLabels(tester), [
      '1950s',
      '1960s',
      '1970s',
      '1980s',
      '1990s',
      '2000s',
      '2010s',
      '2020s',
    ]);
  });

  testWidgets('each decade slot has equal extent in the lane', (tester) async {
    final stories = [
      threadStory('a1', 1952, 'A1'),
      threadStory('a2', 1958, 'A2'),
      threadStory('b', 1964, 'B'),
    ];
    await tester.pumpWidget(
      _scrubber(stories: stories, focusId: 'b', vertical: true),
    );
    final lane = find.byKey(const Key('scrubber-ticks'));
    final slots = find.descendant(of: lane, matching: find.byType(Expanded));
    expect(slots, findsNWidgets(2));
    final h0 = tester.getSize(slots.at(0)).height;
    final h1 = tester.getSize(slots.at(1)).height;
    expect(h0, closeTo(h1, 1));

    await tester.pumpWidget(
      _scrubber(stories: stories, focusId: 'b', vertical: false),
    );
    final slotsH = find.descendant(of: lane, matching: find.byType(Expanded));
    expect(slotsH, findsNWidgets(2));
    final w0 = tester.getSize(slotsH.at(0)).width;
    final w1 = tester.getSize(slotsH.at(1)).width;
    expect(w0, closeTo(w1, 1));
  });

  testWidgets('handle label shows the focused decade 1990s', (tester) async {
    await tester.pumpWidget(
      _scrubber(
        stories: [
          threadStory('old', 1952, 'Old'),
          threadStory('focus', 1994, 'Focus'),
          threadStory('now', 2022, 'Now'),
        ],
        focusId: 'focus',
      ),
    );

    expect(
      tester.widget<Text>(find.byKey(const Key('scrubber-handle'))).data,
      '1990s',
    );
  });

  testWidgets(
    'tap jumps to nearest matching story in that decade without changing density',
    (tester) async {
      await tester.pumpWidget(
        _page([
          _person('far', 1951, 'Far', 'ada'),
          _person('mid', 1955, 'Mid', 'ada'),
          _person('late', 1959, 'Late', 'bea'),
          _person('now', 2022, 'Now', 'ada'),
        ], filter: const ThreadFilter(personIds: {'ada'})),
      );
      await tester.pumpAndSettle();

      expect(_density(tester), FamilyThreadDensity.browse);
      expectOnFocusLine(tester, 'Now');

      await tester.tap(find.text('1950s'));
      await tester.pumpAndSettle();

      expectOnFocusLine(tester, 'Mid');
      expect(_density(tester), FamilyThreadDensity.browse);
    },
  );

  testWidgets('drag moves thread and focus settles on release', (tester) async {
    final store = _MemoryStore();
    await tester.pumpWidget(
      _page([
        threadStory('early', 1952, 'Early'),
        threadStory('middle', 1994, 'Middle'),
        threadStory('now', 2022, 'Now'),
      ], store: store),
    );
    await tester.pumpAndSettle();
    expectOnFocusLine(tester, 'Now');

    final scrubber = tester.getRect(find.byKey(const Key('time-scrubber')));
    final gesture = await tester.startGesture(
      scrubber.bottomCenter - const Offset(0, 4),
    );
    await gesture.moveTo(scrubber.topCenter + const Offset(0, 4));
    await tester.pump();
    await tester.pump();

    expectOnFocusLine(tester, 'Early');
    expect(store.writes, isEmpty);

    await gesture.up();
    await tester.pump();

    expect(store.writes, ['early']);
    expectOnFocusLine(tester, 'Early');
    expect(_density(tester), FamilyThreadDensity.browse);
  });

  testWidgets('a cancelled drag returns focus to the thread', (tester) async {
    final store = _MemoryStore();
    await tester.pumpWidget(
      _page([
        threadStory('early', 1952, 'Early'),
        threadStory('middle', 1994, 'Middle'),
        threadStory('now', 2022, 'Now'),
      ], store: store),
    );
    await tester.pumpAndSettle();
    expectOnFocusLine(tester, 'Now');

    final gesture = await _dragToTop(tester);
    expectOnFocusLine(tester, 'Early');
    expect(store.writes, isEmpty);

    await gesture.cancel();
    await tester.pumpAndSettle();

    expect(store.writes, isEmpty);
    expectOnFocusLine(tester, 'Now');
  });

  testWidgets('a cancel inside the slop still lets the next drag commit', (
    tester,
  ) async {
    final store = _MemoryStore();
    await tester.pumpWidget(
      _page([
        threadStory('early', 1952, 'Early'),
        threadStory('middle', 1994, 'Middle'),
        threadStory('now', 2022, 'Now'),
      ], store: store),
    );
    await tester.pumpAndSettle();

    final scrubber = tester.getRect(find.byKey(const Key('time-scrubber')));
    final gesture = await tester.startGesture(scrubber.center);
    await gesture.moveBy(const Offset(0, 2));
    await gesture.cancel();
    await tester.pump();

    final commit = await _dragToTop(tester);
    await commit.up();
    await tester.pumpAndSettle();

    expect(store.writes, ['early']);
    expectOnFocusLine(tester, 'Early');
  });

  testWidgets('preview resets on a filter change', (tester) async {
    final store = _MemoryStore();
    await tester.pumpWidget(
      _page(
        [
          _person('early', 1952, 'Early', 'ada'),
          _person('now', 2022, 'Now', 'ada'),
        ],
        store: store,
        filter: const ThreadFilter(personIds: {'ada'}),
      ),
    );
    await tester.pumpAndSettle();
    expectOnFocusLine(tester, 'Now');

    await _dragToTop(tester);
    expectOnFocusLine(tester, 'Early');
    expect(store.writes, isEmpty);

    await tester.tap(find.text('Clear filters'));
    await tester.pumpAndSettle();

    expect(store.writes, isEmpty);
    expectOnFocusLine(tester, 'Now');
  });

  testWidgets('preview resets on a family switch', (tester) async {
    final store = _MemoryStore(
      saved: {
        'fam-b': const FamilyThreadOpenState(
          density: FamilyThreadDensity.browse,
          storyId: 'b-old',
        ),
      },
    );
    await tester.pumpWidget(
      _page(
        const [],
        store: store,
        storiesApi: _ByFamily({
          'fam-a': [
            threadStory('early', 1952, 'Early'),
            threadStory('now', 2022, 'Now'),
          ],
          'fam-b': [
            threadStory('b-old', 1990, 'Branch old'),
            threadStory('b-new', 2010, 'Branch new'),
          ],
        }),
        families: TestFamilies([
          MemberFamily(id: 'fam-a', name: 'Ada', createdAt: DateTime.utc(2020)),
          MemberFamily(
            id: 'fam-b',
            name: 'Branch',
            createdAt: DateTime.utc(2021),
          ),
        ]),
      ),
    );
    await tester.pumpAndSettle();
    expectOnFocusLine(tester, 'Now');

    await _dragToTop(tester);
    expectOnFocusLine(tester, 'Early');
    expect(store.writes, isEmpty);

    await tester.tap(find.byKey(const Key('family-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('family-menu-item-fam-b')));
    await tester.pumpAndSettle();

    expect(store.writes, isEmpty);
    expectOnFocusLine(tester, 'Branch old');
  });

  testWidgets(
    'a reload that drops the previewed story returns focus to the thread',
    (tester) async {
      final stories = ThreadStories([
        threadStory('early', 1952, 'Early'),
        threadStory('middle', 1994, 'Middle'),
        threadStory('now', 2022, 'Now'),
      ]);
      final live = FakeTimelineLive();
      final store = _MemoryStore();
      await tester.pumpWidget(
        _page(const [], store: store, storiesApi: stories, live: live),
      );
      await tester.pumpAndSettle();

      final commit = await _dragToTop(tester);
      await commit.up();
      await tester.pump();
      expect(store.writes, ['early']);
      expectOnFocusLine(tester, 'Early');

      await _dragToBottom(tester);
      expectOnFocusLine(tester, 'Now');

      stories.rows = [
        threadStory('early', 1952, 'Early'),
        threadStory('middle', 1994, 'Middle'),
      ];
      live.emit();
      await tester.pumpAndSettle();

      expect(store.writes, ['early']);
      expectOnFocusLine(tester, 'Early');
    },
  );

  testWidgets(
    'crossing the phone width during a drag returns focus to the thread',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(800, 600));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final store = _MemoryStore();
      await tester.pumpWidget(
        _page([
          threadStory('early', 1952, 'Early'),
          threadStory('middle', 1994, 'Middle'),
          threadStory('now', 2022, 'Now'),
        ], store: store),
      );
      await tester.pumpAndSettle();

      await _dragToTop(tester);
      expectOnFocusLine(tester, 'Early');

      await tester.binding.setSurfaceSize(const Size(500, 800));
      await tester.pumpAndSettle();

      expect(store.writes, isEmpty);
      expectOnFocusLine(tester, 'Now');
    },
  );

  testWidgets(
    'slider label reads Timeline scrubber, 1950s to 2020s, showing 1990s',
    (tester) async {
      await tester.pumpWidget(
        _scrubber(
          stories: [
            threadStory('old', 1952, 'Old'),
            threadStory('focus', 1994, 'Focus'),
            threadStory('now', 2022, 'Now'),
          ],
          focusId: 'focus',
        ),
      );

      expect(
        find.bySemanticsLabel(
          'Timeline scrubber, 1950s to 2020s, showing 1990s',
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets('arrow moves one decade and page down moves two', (tester) async {
    final commits = <String>[];
    var focus = 'y1950';
    await tester.pumpWidget(
      MaterialApp(
        theme: albumTheme(),
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) {
              return SizedBox(
                width: 56,
                height: 480,
                child: TimeScrubber(
                  stories: [
                    threadStory('y1950', 1950, 'A'),
                    threadStory('y1960', 1960, 'B'),
                    threadStory('y1970', 1970, 'C'),
                    threadStory('y1980', 1980, 'D'),
                  ],
                  focusStoryId: focus,
                  vertical: true,
                  onPreview: (_) {},
                  onCommit: (id) {
                    commits.add(id);
                    setState(() => focus = id);
                  },
                ),
              );
            },
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const Key('scrubber-handle')));
    await tester.pump();
    commits.clear();

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    expect(commits, ['y1960']);

    await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
    await tester.pump();
    expect(commits, ['y1960', 'y1980']);
  });

  testWidgets('a screen reader steps the scrubber one matching decade', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final commits = <String>[];
    var focus = 'y1950';
    try {
      await tester.pumpWidget(
        MaterialApp(
          theme: albumTheme(),
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) {
                return SizedBox(
                  width: 56,
                  height: 480,
                  child: TimeScrubber(
                    stories: [
                      threadStory('y1950', 1950, 'A'),
                      threadStory('y1960', 1960, 'B'),
                      threadStory('y1970', 1970, 'C'),
                      threadStory('y1980', 1980, 'D'),
                    ],
                    focusStoryId: focus,
                    vertical: true,
                    onPreview: (_) {},
                    onCommit: (id) {
                      commits.add(id);
                      setState(() => focus = id);
                    },
                  ),
                );
              },
            ),
          ),
        ),
      );
      await tester.pump();

      final finder = find.bySemanticsLabel(
        'Timeline scrubber, 1950s to 1980s, showing 1950s',
      );
      final node = tester.getSemantics(finder);
      final data = node.getSemanticsData();
      expect(data.hasAction(SemanticsAction.increase), isTrue);
      expect(data.hasAction(SemanticsAction.decrease), isTrue);

      node.owner!.performAction(node.id, SemanticsAction.increase);
      await tester.pump();

      expect(commits, ['y1960']);
    } finally {
      handle.dispose();
    }
  });

  testWidgets('hides the scrubber when the family has no stories', (
    tester,
  ) async {
    await tester.pumpWidget(_page(const []));
    await tester.pumpAndSettle();

    expect(find.byType(TimeScrubber), findsNothing);
    expect(find.byKey(const Key('time-scrubber')), findsNothing);
  });

  testWidgets('phone chrome stays on window width 599 versus 600 and 650', (
    tester,
  ) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final stories = [
      threadStory('old', 2003, 'Older'),
      threadStory('now', 2014, 'Cedar'),
    ];

    await tester.binding.setSurfaceSize(const Size(599, 900));
    await tester.pumpWidget(_page(stories, window: const Size(599, 900)));
    await tester.pumpAndSettle();
    var scrubber = tester.getRect(find.byKey(const Key('time-scrubber')));
    expect(scrubber.height, closeTo(threadScrubberExtent, 1));
    expect(scrubber.width, greaterThan(threadScrubberExtent + 1));
    var view = tester.getRect(find.byType(ThreadView));
    expect(view.width, closeTo(599, 1));
    var card = tester.getRect(find.byType(StoryCard));
    expect(card.left - view.left, closeTo(72, 1));
    expect(card.right, closeTo(view.right - 16, 1));

    await tester.binding.setSurfaceSize(const Size(600, 900));
    await tester.pumpWidget(_page(stories, window: const Size(600, 900)));
    await tester.pumpAndSettle();
    scrubber = tester.getRect(find.byKey(const Key('time-scrubber')));
    expect(scrubber.width, closeTo(threadScrubberExtent, 1));
    view = tester.getRect(find.byType(ThreadView));
    expect(view.width, closeTo(600 - threadScrubberExtent, 1));
    card = tester.getRect(find.byType(StoryCard));
    expect(card.left - view.left, closeTo(72, 1));
    expect(card.right, closeTo(view.right - 24, 1));

    await tester.binding.setSurfaceSize(const Size(650, 900));
    await tester.pumpWidget(_page(stories, window: const Size(650, 900)));
    await tester.pumpAndSettle();
    scrubber = tester.getRect(find.byKey(const Key('time-scrubber')));
    expect(scrubber.width, closeTo(threadScrubberExtent, 1));
    view = tester.getRect(find.byType(ThreadView));
    expect(view.width, closeTo(650 - threadScrubberExtent, 1));
    card = tester.getRect(find.byType(StoryCard));
    expect(card.left - view.left, closeTo(72, 1));
    expect(card.right, closeTo(view.right - 24, 1));
  });

  testWidgets('single-side tail follows window width at 599 versus 600', (
    tester,
  ) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final stories = [
      threadStory('old', 2003, 'Older'),
      threadStory('now', 2014, 'Cedar'),
    ];

    for (final density in [
      FamilyThreadDensity.browse,
      FamilyThreadDensity.overview,
    ]) {
      final store = _MemoryStore(
        saved: {
          'fam-1': FamilyThreadOpenState(
            density: density,
            storyId: stories.last.id,
          ),
        },
      );
      await tester.binding.setSurfaceSize(const Size(599, 900));
      await tester.pumpWidget(
        _page(stories, store: store, window: const Size(599, 900)),
      );
      await tester.pumpAndSettle();
      var view = tester.getRect(find.byType(ThreadView));
      expect(view.width, closeTo(599, 1));
      final tail16 = _singleSideContentRight(tester);
      expect(tail16, closeTo(view.right - 16, 1), reason: '$density @599');

      await tester.binding.setSurfaceSize(const Size(600, 900));
      await tester.pumpWidget(
        _page(stories, store: store, window: const Size(600, 900)),
      );
      await tester.pumpAndSettle();
      view = tester.getRect(find.byType(ThreadView));
      expect(view.width, closeTo(600 - threadScrubberExtent, 1));
      final tail24 = _singleSideContentRight(tester);
      expect(tail24, closeTo(view.right - 24, 1), reason: '$density @600');
      expect(tail24, closeTo(view.left + 520, 1), reason: '$density @600');
    }
  });
}

List<String?> _tickLabels(WidgetTester tester) {
  return tester
      .widgetList<Text>(
        find.descendant(
          of: find.byKey(const Key('scrubber-ticks')),
          matching: find.byType(Text),
        ),
      )
      .map((text) => text.data)
      .toList();
}

Future<TestGesture> _dragToTop(WidgetTester tester) async {
  final scrubber = tester.getRect(find.byKey(const Key('time-scrubber')));
  final gesture = await tester.startGesture(
    scrubber.bottomCenter - const Offset(0, 4),
  );
  await gesture.moveTo(scrubber.topCenter + const Offset(0, 4));
  await tester.pump();
  await tester.pump();
  return gesture;
}

Future<TestGesture> _dragToBottom(WidgetTester tester) async {
  final scrubber = tester.getRect(find.byKey(const Key('time-scrubber')));
  final gesture = await tester.startGesture(
    scrubber.topCenter + const Offset(0, 4),
  );
  await gesture.moveTo(scrubber.bottomCenter - const Offset(0, 4));
  await tester.pump();
  await tester.pump();
  return gesture;
}

double _singleSideContentRight(WidgetTester tester) {
  if (find.byType(StoryCard).evaluate().isNotEmpty) {
    return tester.getRect(find.byType(StoryCard)).right;
  }
  return tester.getRect(find.byType(DecadeMosaic).first).right;
}

FamilyThreadDensity _density(WidgetTester tester) {
  return tester
      .widget<RadioGroup<FamilyThreadDensity>>(
        find.byType(RadioGroup<FamilyThreadDensity>),
      )
      .groupValue!;
}

Widget _scrubber({
  required List<Story> stories,
  required String focusId,
  ThreadFilter filter = ThreadFilter.cleared,
  bool vertical = true,
}) {
  return MaterialApp(
    theme: albumTheme(),
    home: Scaffold(
      body: SizedBox(
        width: vertical ? 56 : 280,
        height: vertical ? 480 : 56,
        child: TimeScrubber(
          stories: stories,
          filter: filter,
          focusStoryId: focusId,
          vertical: vertical,
          onPreview: (_) {},
          onCommit: (_) {},
        ),
      ),
    ),
  );
}

Widget _page(
  List<Story> stories, {
  _MemoryStore? store,
  ThreadFilter filter = ThreadFilter.cleared,
  StoriesGateway? storiesApi,
  FamiliesGateway? families,
  FakeTimelineLive? live,
  Size? window,
}) {
  return MaterialApp(
    theme: albumTheme(),
    builder: (context, child) {
      if (window == null) return child!;
      return MediaQuery(
        data: MediaQuery.of(context).copyWith(size: window),
        child: child!,
      );
    },
    home: FamilyThreadPage(
      storiesApi: storiesApi ?? ThreadStories(stories),
      familiesApi: families ?? TestFamilies.member(),
      openStateStore: store ?? _MemoryStore(),
      currentUserId: () => 'user-1',
      initialFilter: filter,
      live: live ?? FakeTimelineLive(),
    ),
  );
}

Story _person(String id, int year, String title, String personId) {
  return Story(
    id: id,
    familyId: 'fam-1',
    authorId: 'author',
    status: StoryStatus.published,
    timeframeStart: DateTime.utc(year, 6, 1),
    datePrecision: StoryDatePrecision.year,
    title: title,
    personIds: [personId],
  );
}

class _MemoryStore extends FamilyThreadOpenStateStore {
  _MemoryStore({Map<String, FamilyThreadOpenState>? saved})
    : saved = saved ?? const {};

  final Map<String, FamilyThreadOpenState> saved;
  final writes = <String>[];

  @override
  Future<FamilyThreadOpenState?> read({required String familyId}) async {
    return saved[familyId];
  }

  @override
  Future<void> write({
    required String familyId,
    required FamilyThreadOpenState state,
  }) async {
    writes.add(state.storyId);
  }

  @override
  Future<void> remove({required String familyId}) async {}
}

class _ByFamily extends ThreadStories {
  _ByFamily(this.byFamily) : super(const []);

  final Map<String, List<Story>> byFamily;

  @override
  Future<List<Story>> listPublished(String familyId) async {
    return byFamily[familyId] ?? const [];
  }
}
