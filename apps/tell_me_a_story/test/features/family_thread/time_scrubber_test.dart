import 'dart:ui' show SemanticsAction;

import 'package:flutter/gestures.dart';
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
import 'package:tell_me_a_story/features/family_thread/thread_beat_tile.dart';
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
    final slots = find.descendant(of: lane, matching: find.byType(SizedBox));
    expect(slots, findsNWidgets(2));
    final h0 = tester.getSize(slots.at(0)).height;
    final h1 = tester.getSize(slots.at(1)).height;
    expect(h0, closeTo(h1, 1));

    await tester.pumpWidget(
      _scrubber(stories: stories, focusId: 'b', vertical: false),
    );
    final slotsH = find.descendant(of: lane, matching: find.byType(SizedBox));
    expect(slotsH, findsNWidgets(2));
    final w0 = tester.getSize(slotsH.at(0)).width;
    final w1 = tester.getSize(slotsH.at(1)).width;
    expect(w0, closeTo(w1, 1));
    expect(w0, closeTo(64, 0.5));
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
      tester
          .widget<Text>(
            find.descendant(
              of: find.byKey(const Key('scrubber-handle')),
              matching: find.byType(Text),
            ),
          )
          .data,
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

    final pill = tester.getRect(find.byKey(const Key('scrubber-pill')));
    final gesture = await tester.startGesture(
      pill.bottomCenter - const Offset(0, 4),
    );
    await gesture.moveTo(pill.topCenter + const Offset(0, 4));
    await tester.pump();
    await tester.pump();

    expectOnFocusLine(tester, 'Early');
    expect(store.writes, isEmpty);

    await gesture.up();
    await tester.pumpAndSettle();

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
      await tester.pumpAndSettle();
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

  testWidgets('pill is 48 wide centred in the 56 column', (tester) async {
    await tester.pumpWidget(_dial());
    final column = tester.getRect(find.byType(TimeScrubber));
    final pill = tester.getRect(find.byKey(const Key('scrubber-pill')));
    expect(column.width, closeTo(threadScrubberExtent, 0.5));
    expect(pill.width, closeTo(48, 0.5));
    expect(pill.center.dx, closeTo(column.center.dx, 0.5));
  });

  testWidgets('pill is 12 from the column top', (tester) async {
    await tester.pumpWidget(_dial());
    final column = tester.getRect(find.byType(TimeScrubber));
    final pill = tester.getRect(find.byKey(const Key('scrubber-pill')));
    expect(pill.top - column.top, closeTo(12, 0.5));
  });

  testWidgets('pill is 12 above the Jump to year slot', (tester) async {
    await tester.pumpWidget(_dial());
    final column = tester.getRect(find.byType(TimeScrubber));
    final pill = tester.getRect(find.byKey(const Key('scrubber-pill')));
    expect(column.bottom - pill.bottom, closeTo(12 + 44, 0.5));
  });

  testWidgets(
    'pill fill is albumPillFill with 1px albumPillBorder and stadium ends',
    (tester) async {
      await tester.pumpWidget(_dial());
      final decoration = _shapeOf(tester, 'scrubber-pill');
      expect(decoration.color, albumPillFill);
      expect(decoration.shape, isA<StadiumBorder>());
      final side = (decoration.shape as StadiumBorder).side;
      expect(side.width, 1);
      expect(side.color, albumPillBorder);
    },
  );

  testWidgets('inner padding is 8 at each end', (tester) async {
    await tester.pumpWidget(_dial());
    final pill = tester.getRect(find.byKey(const Key('scrubber-pill')));
    final ticks = tester.getRect(find.byKey(const Key('scrubber-ticks')));
    expect(ticks.top - pill.top, closeTo(8, 0.5));
    expect(pill.bottom - ticks.bottom, closeTo(8, 0.5));
  });

  testWidgets('slot pitch is inner length divided by decades and at least 44', (
    tester,
  ) async {
    await tester.pumpWidget(_dial());
    final pill = tester.getRect(find.byKey(const Key('scrubber-pill')));
    final inner = pill.height - 16;
    const decades = 8;
    final pitch = inner / decades;
    expect(pitch, greaterThanOrEqualTo(44));
    final y0 = tester.getCenter(find.text('1950s')).dy;
    final y1 = tester.getCenter(find.text('1960s')).dy;
    expect(y1 - y0, closeTo(pitch, 1));
  });

  testWidgets('eligible label is Source Sans 3 12 w600 albumMossInk', (
    tester,
  ) async {
    await tester.pumpWidget(_dial());
    final label = _tickText(tester, '1950s');
    expect(label.style?.fontFamily, contains('SourceSans3'));
    expect(label.style?.fontSize, 12);
    expect(label.style?.fontWeight, FontWeight.w600);
    expect(label.style?.color, albumMossInk);
    expect(label.maxLines, 1);
    expect(label.softWrap, isFalse);
    expect(label.overflow, isNot(TextOverflow.ellipsis));
  });

  testWidgets('ineligible label is Source Sans 3 12 w400 albumInkDim', (
    tester,
  ) async {
    await tester.pumpWidget(
      _dial(
        stories: [
          _person('a', 1952, 'A', 'ada'),
          _person('b', 1964, 'B', 'bea'),
        ],
        focusId: 'a',
        filter: const ThreadFilter(personIds: {'ada'}),
      ),
    );
    final label = _tickText(tester, '1960s');
    expect(label.style?.fontFamily, contains('SourceSans3'));
    expect(label.style?.fontSize, 12);
    expect(label.style?.fontWeight, FontWeight.w400);
    expect(label.style?.color, albumInkDim);
  });

  testWidgets('one 4pt albumInkFaint dot sits in each gap', (tester) async {
    await tester.pumpWidget(_dial());
    final dots = find.byKey(const Key('scrubber-gap-dot'));
    expect(dots, findsNWidgets(7));
    for (var i = 0; i < 7; i++) {
      final size = tester.getSize(dots.at(i));
      expect(size.width, closeTo(4, 0.5));
      expect(size.height, closeTo(4, 0.5));
      final box = tester.widget<DecoratedBox>(dots.at(i));
      final decoration = box.decoration as BoxDecoration;
      expect(decoration.color, albumInkFaint);
      expect(decoration.shape, BoxShape.circle);
    }
    final y0 = tester.getCenter(find.text('1950s')).dy;
    final y1 = tester.getCenter(find.text('1960s')).dy;
    expect(tester.getCenter(dots.at(0)).dy, closeTo((y0 + y1) / 2, 1));
    expect(
      find.ancestor(of: dots.first, matching: find.byType(ExcludeSemantics)),
      findsWidgets,
    );
  });

  testWidgets(
    'focused chip is 44 by 28 stadium albumTerracotta with 13 w700 albumWhite',
    (tester) async {
      await tester.pumpWidget(_dial());
      final chip = tester.getRect(find.byKey(const Key('scrubber-handle')));
      expect(chip.width, closeTo(44, 0.5));
      expect(chip.height, closeTo(28, 0.5));
      final decoration = _shapeOf(tester, 'scrubber-handle');
      expect(decoration.color, albumTerracotta);
      expect(decoration.shape, isA<StadiumBorder>());
      final label = tester.widget<Text>(
        find.descendant(
          of: find.byKey(const Key('scrubber-handle')),
          matching: find.byType(Text),
        ),
      );
      expect(label.data, '1990s');
      expect(label.style?.fontFamily, contains('SourceSans3'));
      expect(label.style?.fontSize, 13);
      expect(label.style?.fontWeight, FontWeight.w700);
      expect(label.style?.color, albumWhite);
    },
  );

  testWidgets('chip covers the label of the decade it sits on', (tester) async {
    await tester.pumpWidget(_dial());
    final chip = tester.getRect(find.byKey(const Key('scrubber-handle')));
    final label = tester.getRect(
      find.descendant(
        of: find.byKey(const Key('scrubber-ticks')),
        matching: find.text('1990s'),
      ),
    );
    expect(chip.contains(label.topLeft), isTrue);
    expect(chip.contains(label.bottomRight - const Offset(0.5, 0.5)), isTrue);
  });

  testWidgets(
    'focus ring is 2px albumTerracotta with 2px offset around the whole pill',
    (tester) async {
      await tester.pumpWidget(_dial());
      await tester.tap(find.byType(TimeScrubber));
      await tester.pump();
      final pill = tester.getRect(find.byKey(const Key('scrubber-pill')));
      final ring = tester.getRect(find.byKey(const Key('scrubber-pill-ring')));
      expect(pill.left - ring.left, closeTo(4, 0.5));
      expect(pill.top - ring.top, closeTo(4, 0.5));
      expect(ring.right - pill.right, closeTo(4, 0.5));
      expect(ring.bottom - pill.bottom, closeTo(4, 0.5));
      final decoration = _shapeOf(tester, 'scrubber-pill-ring');
      expect(decoration.shape, isA<StadiumBorder>());
      final side = (decoration.shape as StadiumBorder).side;
      expect(side.width, 2);
      expect(side.color, albumTerracotta);
    },
  );

  testWidgets('story counts are not drawn on the scrubber', (tester) async {
    await tester.pumpWidget(_dial());
    expect(find.text('1'), findsNothing);
    expect(find.text('2'), findsNothing);
    expect(find.textContaining('stories'), findsNothing);
  });

  testWidgets('loading shows an empty pill', (tester) async {
    await tester.pumpWidget(_dial(stories: const [], loading: true));
    final decoration = _shapeOf(tester, 'scrubber-pill');
    expect(decoration.color, albumPillFill);
    expect(decoration.shape, isA<StadiumBorder>());
    final pill = tester.getRect(find.byKey(const Key('scrubber-pill')));
    expect(pill.width, closeTo(48, 0.5));
    expect(find.byKey(const Key('scrubber-handle')), findsNothing);
    expect(find.byKey(const Key('scrubber-gap-dot')), findsNothing);
    expect(find.text('1950s'), findsNothing);
    expect(find.byKey(const Key('scrubber-ticks')), findsNothing);
  });

  testWidgets(
    'at 200% textScaler labels stay full {yyyy}s with no wrap, ellipsis, or scale-down',
    (tester) async {
      await tester.pumpWidget(_dial(textScaler: const TextScaler.linear(2)));
      for (final label in [
        '1950s',
        '1960s',
        '1970s',
        '1980s',
        '1990s',
        '2000s',
        '2010s',
        '2020s',
      ]) {
        final text = _tickText(tester, label);
        expect(text.data, label);
        expect(text.maxLines, 1);
        expect(text.softWrap, isFalse);
        expect(text.overflow, isNot(TextOverflow.ellipsis));
        expect(
          find.ancestor(
            of: find.descendant(
              of: find.byKey(const Key('scrubber-ticks')),
              matching: find.text(label),
            ),
            matching: find.byType(FittedBox),
          ),
          findsNothing,
        );
      }
    },
  );

  testWidgets('tap animates 250ms and cuts with reduced motion', (
    tester,
  ) async {
    await tester.pumpWidget(_liveDial());
    final from = tester.getCenter(find.byKey(const Key('scrubber-handle'))).dy;
    final target = _tickCenter(tester, '1950s').dy;

    await tester.tap(find.text('1950s'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 125));
    final mid = tester.getCenter(find.byKey(const Key('scrubber-handle'))).dy;
    expect(mid, lessThan(from - 1));
    expect(mid, greaterThan(target + 1));

    await tester.pump(const Duration(milliseconds: 125));
    expect(
      tester.getCenter(find.byKey(const Key('scrubber-handle'))).dy,
      closeTo(target, 1),
    );

    await tester.pumpWidget(_liveDial(disableAnimations: true));
    await tester.pumpAndSettle();
    await tester.tap(find.text('1950s'));
    await tester.pump();
    expect(
      tester.getCenter(find.byKey(const Key('scrubber-handle'))).dy,
      closeTo(_tickCenter(tester, '1950s').dy, 1),
    );
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets(
    'tap on an ineligible decade goes to the nearest eligible decade',
    (tester) async {
      final commits = <String>[];
      await tester.pumpWidget(
        _liveDial(
          stories: [
            threadStory('y1950', 1952, 'A'),
            threadStory('y1990', 1994, 'B'),
            threadStory('y2020', 2022, 'C'),
          ],
          focusId: 'y2020',
          onCommit: commits.add,
        ),
      );
      final from = tester
          .getCenter(find.byKey(const Key('scrubber-handle')))
          .dy;
      await tester.tap(find.text('1970s'));
      await tester.pump();
      expect(commits, ['y1950']);
      await tester.pump(const Duration(milliseconds: 125));
      final mid = tester.getCenter(find.byKey(const Key('scrubber-handle'))).dy;
      expect(mid, lessThan(from - 1));
      expect(mid, greaterThan(_tickCenter(tester, '1950s').dy + 1));
      await tester.pump(const Duration(milliseconds: 125));
      expect(
        tester.getCenter(find.byKey(const Key('scrubber-handle'))).dy,
        closeTo(_tickCenter(tester, '1950s').dy, 1),
      );
    },
  );

  testWidgets('key step animates like a tap', (tester) async {
    await tester.pumpWidget(_liveDial(focusId: 'old'));
    await tester.tap(find.byKey(const Key('scrubber-handle')));
    await tester.pump();
    final from = tester.getCenter(find.byKey(const Key('scrubber-handle'))).dy;
    final target = _tickCenter(tester, '1990s').dy;

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 125));
    final mid = tester.getCenter(find.byKey(const Key('scrubber-handle'))).dy;
    expect(mid, greaterThan(from + 1));
    expect(mid, lessThan(target - 1));
  });

  testWidgets('home and end reach the oldest and newest eligible decade', (
    tester,
  ) async {
    final commits = <String>[];
    await tester.pumpWidget(_liveDial(onCommit: commits.add));
    await tester.tap(find.byKey(const Key('scrubber-handle')));
    await tester.pump();
    commits.clear();

    final from = tester.getCenter(find.byKey(const Key('scrubber-handle'))).dy;
    await tester.sendKeyEvent(LogicalKeyboardKey.home);
    await tester.pump();
    expect(commits, ['old']);
    await tester.pump(const Duration(milliseconds: 125));
    final mid = tester.getCenter(find.byKey(const Key('scrubber-handle'))).dy;
    expect(mid, lessThan(from - 1));
    expect(mid, greaterThan(_tickCenter(tester, '1950s').dy + 1));
    await tester.pump(const Duration(milliseconds: 125));
    expect(
      tester.getCenter(find.byKey(const Key('scrubber-handle'))).dy,
      closeTo(_tickCenter(tester, '1950s').dy, 1),
    );

    await tester.sendKeyEvent(LogicalKeyboardKey.end);
    await tester.pump();
    expect(commits, ['old', 'now']);
    await tester.pump(const Duration(milliseconds: 250));
    expect(
      tester.getCenter(find.byKey(const Key('scrubber-handle'))).dy,
      closeTo(_tickCenter(tester, '2020s').dy, 1),
    );
  });

  testWidgets('page down moves two eligible decades', (tester) async {
    final commits = <String>[];
    await tester.pumpWidget(
      _liveDial(
        stories: [
          threadStory('y1950', 1950, 'A'),
          threadStory('y1960', 1960, 'B'),
          threadStory('y1970', 1970, 'C'),
          threadStory('y1980', 1980, 'D'),
        ],
        focusId: 'y1950',
        onCommit: commits.add,
      ),
    );
    await tester.tap(find.byKey(const Key('scrubber-handle')));
    await tester.pump();
    commits.clear();

    await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
    await tester.pump();
    expect(commits, ['y1970']);
  });

  testWidgets('a held arrow never runs ahead of the chip', (tester) async {
    await tester.pumpWidget(
      _liveDial(
        stories: [
          threadStory('y1950', 1950, 'A'),
          threadStory('y1960', 1960, 'B'),
          threadStory('y1970', 1970, 'C'),
          threadStory('y1980', 1980, 'D'),
        ],
        focusId: 'y1950',
      ),
    );
    await tester.tap(find.byKey(const Key('scrubber-handle')));
    await tester.pump();
    final start = tester.getCenter(find.byKey(const Key('scrubber-handle'))).dy;
    final second = _tickCenter(tester, '1970s').dy;

    await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));
    final first = tester.getCenter(find.byKey(const Key('scrubber-handle'))).dy;
    expect(first, greaterThan(start + 1));
    expect(first, lessThan(_tickCenter(tester, '1960s').dy - 1));
    await tester.sendKeyRepeatEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));
    await tester.sendKeyRepeatEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 90));
    final held = tester.getCenter(find.byKey(const Key('scrubber-handle'))).dy;
    expect(held, greaterThan(first - 1));
    expect(held, lessThan(second - 1));
  });

  testWidgets(
    'a key during animation retargets from the current chip position',
    (tester) async {
      await tester.pumpWidget(
        _liveDial(
          stories: [
            threadStory('y1950', 1950, 'A'),
            threadStory('y1960', 1960, 'B'),
            threadStory('y1970', 1970, 'C'),
          ],
          focusId: 'y1950',
        ),
      );
      await tester.tap(find.byKey(const Key('scrubber-handle')));
      await tester.pump();

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      final mid = tester.getCenter(find.byKey(const Key('scrubber-handle'))).dy;

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
      final after = tester
          .getCenter(find.byKey(const Key('scrubber-handle')))
          .dy;
      expect(after, closeTo(mid, 8));
      expect(after, greaterThan(mid - 1));
    },
  );

  testWidgets('one decade shows the chip on its label and stays a slider', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    try {
      await tester.pumpWidget(
        _dial(stories: [threadStory('only', 1994, 'Only')], focusId: 'only'),
      );
      expect(find.text('1990s'), findsWidgets);
      final chip = tester.getRect(find.byKey(const Key('scrubber-handle')));
      final label = tester.getRect(
        find.descendant(
          of: find.byKey(const Key('scrubber-ticks')),
          matching: find.text('1990s'),
        ),
      );
      expect(chip.contains(label.center), isTrue);
      expect(
        tester
            .getSemantics(find.bySemanticsLabel(RegExp('Timeline scrubber')))
            .flagsCollection
            .isSlider,
        isTrue,
      );
    } finally {
      handle.dispose();
    }
  });

  testWidgets(
    'filters change recolours labels; chip follows the thread focus and does not pick a decade by itself',
    (tester) async {
      final commits = <String>[];
      var filter = const ThreadFilter(personIds: {'ada'});
      await tester.pumpWidget(
        MaterialApp(
          theme: albumTheme(),
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) {
                return Column(
                  children: [
                    TextButton(
                      onPressed: () => setState(
                        () => filter = const ThreadFilter(personIds: {'bea'}),
                      ),
                      child: const Text('swap'),
                    ),
                    SizedBox(
                      width: 56,
                      height: 480,
                      child: TimeScrubber(
                        stories: [
                          _person('a', 1952, 'A', 'ada'),
                          _person('b', 1964, 'B', 'bea'),
                          _person('c', 1994, 'C', 'ada'),
                        ],
                        filter: filter,
                        focusStoryId: 'c',
                        vertical: true,
                        onPreview: (_) {},
                        onCommit: commits.add,
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      );
      expect(_tickText(tester, '1950s').style?.color, albumMossInk);
      expect(_tickText(tester, '1960s').style?.color, albumInkDim);
      expect(
        tester.getCenter(find.byKey(const Key('scrubber-handle'))).dy,
        closeTo(_tickCenter(tester, '1990s').dy, 1),
      );

      await tester.tap(find.text('swap'));
      await tester.pump();
      expect(_tickText(tester, '1950s').style?.color, albumInkDim);
      expect(_tickText(tester, '1960s').style?.color, albumMossInk);
      expect(_tickText(tester, '1990s').style?.color, albumInkDim);
      expect(commits, isEmpty);
      expect(
        tester.getCenter(find.byKey(const Key('scrubber-handle'))).dy,
        closeTo(_tickCenter(tester, '1990s').dy, 1),
      );
    },
  );

  testWidgets('thread focus move slides the chip with no commit loop', (
    tester,
  ) async {
    final commits = <String>[];
    var focus = 'focus';
    await tester.pumpWidget(
      MaterialApp(
        theme: albumTheme(),
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) {
              return Column(
                children: [
                  TextButton(
                    onPressed: () => setState(() => focus = 'now'),
                    child: const Text('move'),
                  ),
                  SizedBox(
                    width: 56,
                    height: 480,
                    child: TimeScrubber(
                      stories: [
                        threadStory('old', 1952, 'Old'),
                        threadStory('focus', 1994, 'Focus'),
                        threadStory('now', 2022, 'Now'),
                      ],
                      focusStoryId: focus,
                      vertical: true,
                      onPreview: (_) {},
                      onCommit: commits.add,
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
    final from = tester.getCenter(find.byKey(const Key('scrubber-handle'))).dy;
    final target = _tickCenter(tester, '2020s').dy;

    await tester.tap(find.text('move'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    final mid = tester.getCenter(find.byKey(const Key('scrubber-handle'))).dy;
    expect(mid, greaterThan(from + 1));
    expect(mid, lessThan(target - 1));
    expect(commits, isEmpty);

    await tester.pump(const Duration(milliseconds: 100));
    expect(
      tester.getCenter(find.byKey(const Key('scrubber-handle'))).dy,
      closeTo(target, 1),
    );
    expect(commits, isEmpty);
  });

  testWidgets('reduced motion cuts the chip follow when thread focus moves', (
    tester,
  ) async {
    var focus = 'focus';
    await tester.pumpWidget(
      MaterialApp(
        theme: albumTheme(),
        builder: (context, child) {
          return MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: child!,
          );
        },
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) {
              return Column(
                children: [
                  TextButton(
                    onPressed: () => setState(() => focus = 'now'),
                    child: const Text('move'),
                  ),
                  SizedBox(
                    width: 56,
                    height: 480,
                    child: TimeScrubber(
                      stories: [
                        threadStory('old', 1952, 'Old'),
                        threadStory('focus', 1994, 'Focus'),
                        threadStory('now', 2022, 'Now'),
                      ],
                      focusStoryId: focus,
                      vertical: true,
                      onPreview: (_) {},
                      onCommit: (_) {},
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );

    await tester.tap(find.text('move'));
    await tester.pump();
    expect(
      tester.getCenter(find.byKey(const Key('scrubber-handle'))).dy,
      closeTo(_tickCenter(tester, '2020s').dy, 1),
    );
    await tester.pump(const Duration(milliseconds: 50));
    expect(
      tester.getCenter(find.byKey(const Key('scrubber-handle'))).dy,
      closeTo(_tickCenter(tester, '2020s').dy, 1),
    );
  });

  testWidgets('slider value text is 1990s', (tester) async {
    final handle = tester.ensureSemantics();
    try {
      await tester.pumpWidget(_dial());
      final data = tester
          .getSemantics(
            find.bySemanticsLabel(
              'Timeline scrubber, 1950s to 2020s, showing 1990s',
            ),
          )
          .getSemanticsData();
      expect(data.value, '1990s');
    } finally {
      handle.dispose();
    }
  });

  testWidgets(
    'scrubber tap jump uses 250ms and the next thread settle stays 200ms',
    (tester) async {
      await tester.pumpWidget(
        _page([
          threadStory('old', 1980, 'Older'),
          threadStory('mid', 1996, 'Middle'),
          threadStory('now', 2004, 'Newest'),
        ]),
      );
      await tester.pumpAndSettle();
      expectOnFocusLine(tester, 'Newest');

      await tester.tap(find.text('1980s'));
      await tester.pump();
      final start = _threadPixels(tester);
      await tester.pump(const Duration(milliseconds: 200));
      final at200 = _threadPixels(tester);
      expect((at200 - start).abs(), greaterThan(1));
      expect(find.widgetWithText(ThreadBeatTile, 'Older'), findsOneWidget);
      final line = tester.getRect(find.byType(ThreadView)).center.dy;
      final olderY = tester
          .getRect(find.widgetWithText(ThreadBeatTile, 'Older'))
          .center
          .dy;
      expect((olderY - line).abs(), greaterThan(1));

      await tester.pump(const Duration(milliseconds: 50));
      await tester.pump();
      expectOnFocusLine(tester, 'Older');

      final thread = tester.getRect(find.byType(ThreadView));
      await tester.tapAt(Offset(thread.left + 8, thread.center.dy));
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pumpAndSettle();
      expectOnFocusLine(tester, 'Middle');
    },
  );

  testWidgets('desktop wheel scroll updates thread focus and the dial chip', (
    tester,
  ) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.binding.setSurfaceSize(const Size(1280, 800));
    final handle = tester.ensureSemantics();
    try {
      await tester.pumpWidget(
        _page([
          for (var year = 1960; year <= 2022; year++)
            threadStory('y$year', year, 'Y$year'),
        ], window: const Size(1280, 800)),
      );
      await tester.pumpAndSettle();
      expect(
        find.bySemanticsLabel(
          'Timeline scrubber, 1960s to 2020s, showing 2020s',
        ),
        findsOneWidget,
      );

      final thread = tester.getRect(find.byType(ThreadView));
      await tester.sendEventToBinding(
        PointerScrollEvent(
          position: thread.center,
          scrollDelta: const Offset(0, -4000),
        ),
      );
      await tester.pump();
      await tester.pumpAndSettle();

      final label = tester
          .getSemantics(find.bySemanticsLabel(RegExp('Timeline scrubber')))
          .getSemanticsData()
          .label;
      expect(label, isNot(contains('showing 2020s')));
      final showing = RegExp(r'showing (\d{4}s)').firstMatch(label)!.group(1)!;
      expect(
        tester.getCenter(find.byKey(const Key('scrubber-handle'))).dy,
        closeTo(_tickCenter(tester, showing).dy, 1),
      );
      await tester.pump(const Duration(milliseconds: 250));
      expect(
        tester
            .getSemantics(find.bySemanticsLabel(RegExp('Timeline scrubber')))
            .getSemanticsData()
            .label,
        label,
      );
    } finally {
      handle.dispose();
    }
  });

  testWidgets('stories that add a decade snap the chip to the new slot index', (
    tester,
  ) async {
    var stories = [
      threadStory('old', 1952, 'Old'),
      threadStory('focus', 1994, 'Focus'),
      threadStory('now', 2022, 'Now'),
    ];
    await tester.pumpWidget(
      MaterialApp(
        theme: albumTheme(),
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) {
              return Column(
                children: [
                  TextButton(
                    onPressed: () => setState(() {
                      stories = [
                        threadStory('older', 1942, 'Older'),
                        ...stories,
                      ];
                    }),
                    child: const Text('add'),
                  ),
                  SizedBox(
                    width: 56,
                    height: 480,
                    child: TimeScrubber(
                      stories: stories,
                      focusStoryId: 'focus',
                      vertical: true,
                      onPreview: (_) {},
                      onCommit: (_) {},
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
    final before = tester
        .getCenter(find.byKey(const Key('scrubber-handle')))
        .dy;
    expect(before, closeTo(_tickCenter(tester, '1990s').dy, 1));

    await tester.tap(find.text('add'));
    await tester.pump();
    expect(
      tester.getCenter(find.byKey(const Key('scrubber-handle'))).dy,
      closeTo(_tickCenter(tester, '1990s').dy, 1),
    );
    expect(
      tester.getCenter(find.byKey(const Key('scrubber-handle'))).dy,
      isNot(closeTo(before, 1)),
    );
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

  testWidgets('drag moves chip continuously at a mid slot position', (
    tester,
  ) async {
    await tester.pumpWidget(_liveDial());
    final y1990 = _tickCenter(tester, '1990s').dy;
    final y2000 = _tickCenter(tester, '2000s').dy;
    final mid = (y1990 + y2000) / 2;
    final gesture = await tester.startGesture(
      tester.getCenter(find.byKey(const Key('scrubber-handle'))),
    );
    await gesture.moveTo(
      Offset(tester.getCenter(find.byKey(const Key('scrubber-pill'))).dx, mid),
    );
    await tester.pump();
    final chipY = tester.getCenter(find.byKey(const Key('scrubber-handle'))).dy;
    expect(chipY, greaterThan(y1990 + 1));
    expect(chipY, lessThan(y2000 - 1));
    expect(chipY, closeTo(mid, 2));
    await gesture.up();
    await tester.pumpAndSettle();
  });

  testWidgets(
    'drag clamps chip between oldest and newest eligible decade centres',
    (tester) async {
      await tester.pumpWidget(
        _liveDial(
          stories: [
            _person('old', 1952, 'Old', 'bea'),
            _person('first', 1964, 'First', 'ada'),
            _person('last', 2004, 'Last', 'ada'),
            _person('new', 2022, 'New', 'bea'),
          ],
          focusId: 'first',
          filter: const ThreadFilter(personIds: {'ada'}),
        ),
      );
      final first = _tickCenter(tester, '1960s').dy;
      final last = _tickCenter(tester, '2000s').dy;
      final pill = tester.getRect(find.byKey(const Key('scrubber-pill')));
      final gesture = await tester.startGesture(
        tester.getCenter(find.byKey(const Key('scrubber-handle'))),
      );
      await gesture.moveTo(Offset(pill.center.dx, pill.top + 2));
      await tester.pump();
      expect(
        tester.getCenter(find.byKey(const Key('scrubber-handle'))).dy,
        closeTo(first, 2),
      );
      await gesture.moveTo(Offset(pill.center.dx, pill.bottom - 2));
      await tester.pump();
      expect(
        tester.getCenter(find.byKey(const Key('scrubber-handle'))).dy,
        closeTo(last, 2),
      );
      await gesture.up();
      await tester.pumpAndSettle();
    },
  );

  testWidgets('release under 50 pt per s snaps to nearest eligible decade', (
    tester,
  ) async {
    final commits = <String>[];
    await tester.pumpWidget(_liveDial(focusId: 'old', onCommit: commits.add));
    final from = _tickCenter(tester, '1950s');
    final next = _tickCenter(tester, '1960s');
    final gesture = await tester.startGesture(from);
    await gesture.moveTo(Offset(from.dx, from.dy + (next.dy - from.dy) * 0.4));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();
    expect(commits, ['old']);
    expect(
      tester.getCenter(find.byKey(const Key('scrubber-handle'))).dy,
      closeTo(from.dy, 1),
    );
  });

  testWidgets(
    'release at or above 50 pt per s projects v times 0 point 25 seconds',
    (tester) async {
      final commits = <String>[];
      await tester.pumpWidget(
        _liveDial(
          stories: [
            threadStory('y1950', 1950, 'A'),
            threadStory('y1960', 1960, 'B'),
            threadStory('y1970', 1970, 'C'),
            threadStory('y1980', 1980, 'D'),
            threadStory('y1990', 1990, 'E'),
          ],
          focusId: 'y1950',
          onCommit: commits.add,
        ),
      );
      await tester.fling(
        find.byKey(const Key('scrubber-handle')),
        const Offset(0, 80),
        800,
      );
      await tester.pumpAndSettle();
      expect(commits, hasLength(1));
      expect(commits.single, isNot('y1950'));
      expect(
        tester.getCenter(find.byKey(const Key('scrubber-handle'))).dy,
        greaterThan(_tickCenter(tester, '1960s').dy - 1),
      );
    },
  );

  testWidgets(
    'glide uses easeOutCubic over 250 plus 25 per decade capped at 450 ms',
    (tester) async {
      await tester.pumpWidget(_liveDial(focusId: 'old'));
      final from = _tickCenter(tester, '1950s').dy;
      final target = _tickCenter(tester, '1990s').dy;
      final gesture = await tester.startGesture(_tickCenter(tester, '1950s'));
      await gesture.moveTo(
        Offset(_tickCenter(tester, '1950s').dx, from + (target - from) * 0.7),
      );
      await tester.pump();
      await gesture.up();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      final mid = tester.getCenter(find.byKey(const Key('scrubber-handle'))).dy;
      expect(mid, greaterThan(from + 1));
      expect(mid, lessThan(target - 1));
      await tester.pump(const Duration(milliseconds: 250));
      expect(
        tester.getCenter(find.byKey(const Key('scrubber-handle'))).dy,
        closeTo(target, 1),
      );
    },
  );

  testWidgets('glide does not overshoot the snap decade', (tester) async {
    await tester.pumpWidget(_liveDial(focusId: 'old'));
    final target = _tickCenter(tester, '1990s').dy;
    final from = _tickCenter(tester, '1950s').dy;
    final gesture = await tester.startGesture(_tickCenter(tester, '1950s'));
    await gesture.moveTo(
      Offset(_tickCenter(tester, '1950s').dx, from + (target - from) * 0.7),
    );
    await tester.pump();
    await gesture.up();
    await tester.pump();
    for (var ms = 0; ms < 400; ms += 50) {
      await tester.pump(const Duration(milliseconds: 50));
      expect(
        tester.getCenter(find.byKey(const Key('scrubber-handle'))).dy,
        lessThanOrEqualTo(target + 1),
      );
    }
  });

  testWidgets('fling ends with one onCommit', (tester) async {
    final commits = <String>[];
    await tester.pumpWidget(_liveDial(onCommit: commits.add));
    await tester.fling(
      find.byKey(const Key('scrubber-handle')),
      const Offset(0, -120),
      1000,
    );
    await tester.pump();
    expect(commits, isEmpty);
    await tester.pumpAndSettle();
    expect(commits, hasLength(1));
  });

  testWidgets(
    'drag and glide fire onPreview once per eligible decade crossed',
    (tester) async {
      final preview = <String?>[];
      await tester.pumpWidget(
        _liveDial(
          stories: [
            threadStory('y1950', 1950, 'A'),
            threadStory('y1960', 1960, 'B'),
            threadStory('y1970', 1970, 'C'),
            threadStory('y1980', 1980, 'D'),
          ],
          focusId: 'y1950',
          onPreview: preview.add,
        ),
      );
      final gesture = await tester.startGesture(_tickCenter(tester, '1950s'));
      await gesture.moveTo(_tickCenter(tester, '1960s'));
      await tester.pump();
      await gesture.moveTo(_tickCenter(tester, '1970s'));
      await tester.pump();
      await gesture.moveTo(_tickCenter(tester, '1980s'));
      await tester.pump();
      expect(preview.whereType<String>().toList(), ['y1960', 'y1970', 'y1980']);
      await gesture.up();
      await tester.pumpAndSettle();
      preview.clear();
      await tester.fling(
        find.byKey(const Key('scrubber-handle')),
        const Offset(0, -90),
        900,
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 80));
      expect(preview.whereType<String>(), isNotEmpty);
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'press during glide stops without commit then drag commits once',
    (tester) async {
      final commits = <String>[];
      await tester.pumpWidget(_liveDial(focusId: 'old', onCommit: commits.add));
      await tester.fling(
        find.byKey(const Key('scrubber-handle')),
        const Offset(0, 160),
        900,
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 40));
      expect(commits, isEmpty);
      final held = tester
          .getCenter(find.byKey(const Key('scrubber-handle')))
          .dy;
      final gesture = await tester.startGesture(
        tester.getCenter(find.byKey(const Key('scrubber-handle'))),
      );
      await gesture.moveBy(const Offset(0, 24));
      await tester.pump();
      expect(
        tester.getCenter(find.byKey(const Key('scrubber-handle'))).dy,
        closeTo(held, 4),
      );
      expect(commits, isEmpty);
      await gesture.moveTo(_tickCenter(tester, '1950s'));
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();
      expect(commits, ['old']);
    },
  );

  testWidgets(
    'catch release away from chip settles at caught decade not press point',
    (tester) async {
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.binding.setSurfaceSize(const Size(800, 700));
      final commits = <String>[];
      var focus = 'focus';
      await tester.pumpWidget(
        MaterialApp(
          theme: albumTheme(),
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) {
                return Column(
                  children: [
                    TextButton(
                      onPressed: () => setState(() => focus = 'now'),
                      child: const Text('move'),
                    ),
                    SizedBox(
                      width: 56,
                      height: 560,
                      child: TimeScrubber(
                        stories: [
                          threadStory('old', 1952, 'Old'),
                          threadStory('focus', 1994, 'Focus'),
                          threadStory('now', 2022, 'Now'),
                        ],
                        focusStoryId: focus,
                        vertical: true,
                        onPreview: (_) {},
                        onCommit: (id) {
                          commits.add(id);
                          setState(() => focus = id);
                        },
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      );
      MouseRegion region() {
        return tester.widget<MouseRegion>(
          find.descendant(
            of: find.byType(TimeScrubber),
            matching: find.byWidgetPredicate(
              (widget) =>
                  widget is MouseRegion &&
                  (widget.cursor == SystemMouseCursors.grab ||
                      widget.cursor == SystemMouseCursors.grabbing),
            ),
          ),
        );
      }

      await tester.fling(
        find.byKey(const Key('scrubber-handle')),
        const Offset(0, 160),
        900,
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
      expect(commits, isEmpty);
      final caughtY = tester
          .getCenter(find.byKey(const Key('scrubber-handle')))
          .dy;
      final pressAt1950 = _tickCenter(tester, '1950s');
      expect((caughtY - pressAt1950.dy).abs(), greaterThan(20));
      expect(
        tester.getCenter(find.byKey(const Key('scrubber-handle'))).dy,
        greaterThan(_tickCenter(tester, '1990s').dy + 1),
      );

      final gesture = await tester.startGesture(pressAt1950);
      await tester.pump();
      expect(region().cursor, SystemMouseCursors.grabbing);
      await gesture.up();
      await tester.pumpAndSettle();

      expect(commits, hasLength(1));
      expect(commits.single, isNot('old'));
      expect(
        tester.getCenter(find.byKey(const Key('scrubber-handle'))).dy,
        isNot(closeTo(pressAt1950.dy, 4)),
      );
      expect(
        tester.getCenter(find.byKey(const Key('scrubber-handle'))).dy,
        greaterThan(_tickCenter(tester, '1990s').dy + 1),
      );
      expect(region().cursor, SystemMouseCursors.grab);

      await tester.tap(find.text('move'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      final followMid = tester
          .getCenter(find.byKey(const Key('scrubber-handle')))
          .dy;
      expect(followMid, greaterThan(caughtY + 1));
      expect(followMid, lessThan(_tickCenter(tester, '2020s').dy + 2));
      expect(commits, hasLength(1));
      await tester.pumpAndSettle();

      final tapFrom = tester
          .getCenter(find.byKey(const Key('scrubber-handle')))
          .dy;
      final tapTarget = _tickCenter(tester, '1950s').dy;
      await tester.tap(find.text('1950s'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 125));
      final tapMid = tester
          .getCenter(find.byKey(const Key('scrubber-handle')))
          .dy;
      expect(tapMid, lessThan(tapFrom - 1));
      expect(tapMid, greaterThan(tapTarget + 1));
    },
  );

  testWidgets(
    'catch release outside pill does not swallow the next normal tap',
    (tester) async {
      final commits = <String>[];
      await tester.pumpWidget(_liveDial(onCommit: commits.add));
      await tester.fling(
        find.byKey(const Key('scrubber-handle')),
        const Offset(0, 160),
        900,
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
      expect(commits, isEmpty);
      final pressAt1950 = _tickCenter(tester, '1950s');
      final pill = tester.getRect(find.byKey(const Key('scrubber-pill')));
      final gesture = await tester.startGesture(pressAt1950);
      await tester.pump();
      final outside = Offset(pill.right + 24, pressAt1950.dy);
      await gesture.moveTo(outside);
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();
      expect(commits, hasLength(1));

      await tester.tap(find.text('1950s'));
      await tester.pumpAndSettle();
      expect(commits, hasLength(2));
      expect(commits.last, 'old');
    },
  );

  testWidgets(
    'pointer cancel right after catching glide returns to showing decade',
    (tester) async {
      final commits = <String>[];
      await tester.pumpWidget(_liveDial(onCommit: commits.add));
      final showingY = tester
          .getCenter(find.byKey(const Key('scrubber-handle')))
          .dy;
      await tester.fling(
        find.byKey(const Key('scrubber-handle')),
        const Offset(0, 160),
        900,
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
      expect(commits, isEmpty);
      final gesture = await tester.startGesture(
        tester.getCenter(find.byKey(const Key('scrubber-handle'))),
      );
      await tester.pump();
      await gesture.cancel();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(commits, isEmpty);
      expect(
        tester.getCenter(find.byKey(const Key('scrubber-handle'))).dy,
        greaterThan(showingY + 1),
      );
      await tester.pumpAndSettle();
      expect(
        tester.getCenter(find.byKey(const Key('scrubber-handle'))).dy,
        closeTo(showingY, 2),
      );
      expect(commits, isEmpty);
    },
  );

  testWidgets('pointer cancel returns chip in 200 ms with no commit', (
    tester,
  ) async {
    final commits = <String>[];
    await tester.pumpWidget(_liveDial(onCommit: commits.add));
    final committed = tester
        .getCenter(find.byKey(const Key('scrubber-handle')))
        .dy;
    final gesture = await tester.startGesture(
      tester.getCenter(find.byKey(const Key('scrubber-handle'))),
    );
    await gesture.moveTo(_tickCenter(tester, '1950s'));
    await tester.pump();
    await gesture.cancel();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    final mid = tester.getCenter(find.byKey(const Key('scrubber-handle'))).dy;
    expect(mid, lessThan(committed - 1));
    expect(commits, isEmpty);
    await tester.pump(const Duration(milliseconds: 100));
    expect(
      tester.getCenter(find.byKey(const Key('scrubber-handle'))).dy,
      closeTo(committed, 1),
    );
    expect(commits, isEmpty);
  });

  testWidgets('detent crossing invokes selectionClick', (tester) async {
    final haptics = <Object?>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'HapticFeedback.vibrate') {
          haptics.add(call.arguments);
        }
        return null;
      },
    );
    addTearDown(() {
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      );
    });
    await tester.pumpWidget(_liveDial(focusId: 'old'));
    final gesture = await tester.startGesture(_tickCenter(tester, '1950s'));
    await gesture.moveTo(_tickCenter(tester, '1990s'));
    await tester.pump();
    expect(haptics, isNotEmpty);
    expect(haptics, contains('HapticFeedbackType.selectionClick'));
    await gesture.up();
    await tester.pumpAndSettle();
  });

  testWidgets('pill shows grab cursor and grabbing while dragging', (
    tester,
  ) async {
    await tester.pumpWidget(_liveDial());
    MouseRegion region() {
      return tester.widget<MouseRegion>(
        find.descendant(
          of: find.byType(TimeScrubber),
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is MouseRegion &&
                (widget.cursor == SystemMouseCursors.grab ||
                    widget.cursor == SystemMouseCursors.grabbing),
          ),
        ),
      );
    }

    expect(region().cursor, SystemMouseCursors.grab);
    final gesture = await tester.startGesture(
      tester.getCenter(find.byKey(const Key('scrubber-handle'))),
    );
    await gesture.moveBy(const Offset(0, 24));
    await tester.pump();
    expect(region().cursor, SystemMouseCursors.grabbing);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(region().cursor, SystemMouseCursors.grab);
  });

  testWidgets('reduced motion drag still follows pointer one to one', (
    tester,
  ) async {
    await tester.pumpWidget(_liveDial(disableAnimations: true));
    final y1990 = _tickCenter(tester, '1990s').dy;
    final y2000 = _tickCenter(tester, '2000s').dy;
    final mid = (y1990 + y2000) / 2;
    final gesture = await tester.startGesture(
      tester.getCenter(find.byKey(const Key('scrubber-handle'))),
    );
    await gesture.moveTo(
      Offset(tester.getCenter(find.byKey(const Key('scrubber-pill'))).dx, mid),
    );
    await tester.pump();
    expect(
      tester.getCenter(find.byKey(const Key('scrubber-handle'))).dy,
      closeTo(mid, 2),
    );
    await gesture.up();
    await tester.pump();
  });

  testWidgets('reduced motion release snap has no glide frames', (
    tester,
  ) async {
    final commits = <String>[];
    await tester.pumpWidget(
      _liveDial(disableAnimations: true, onCommit: commits.add),
    );
    final gesture = await tester.startGesture(
      tester.getCenter(find.byKey(const Key('scrubber-handle'))),
    );
    await gesture.moveTo(_tickCenter(tester, '1950s'));
    await tester.pump();
    await gesture.up();
    await tester.pump();
    expect(commits, ['old']);
    expect(
      tester.getCenter(find.byKey(const Key('scrubber-handle'))).dy,
      closeTo(_tickCenter(tester, '1950s').dy, 1),
    );
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('reduced motion pointer cancel is instant', (tester) async {
    final commits = <String>[];
    await tester.pumpWidget(
      _liveDial(disableAnimations: true, onCommit: commits.add),
    );
    final committed = tester
        .getCenter(find.byKey(const Key('scrubber-handle')))
        .dy;
    final gesture = await tester.startGesture(
      tester.getCenter(find.byKey(const Key('scrubber-handle'))),
    );
    await gesture.moveTo(_tickCenter(tester, '1950s'));
    await tester.pump();
    await gesture.cancel();
    await tester.pump();
    expect(
      tester.getCenter(find.byKey(const Key('scrubber-handle'))).dy,
      closeTo(committed, 1),
    );
    expect(commits, isEmpty);
  });

  testWidgets('one decade drag does not change preview or commit', (
    tester,
  ) async {
    final preview = <String?>[];
    final commits = <String>[];
    await tester.pumpWidget(
      _liveDial(
        stories: [threadStory('only', 1994, 'Only')],
        focusId: 'only',
        onPreview: preview.add,
        onCommit: commits.add,
      ),
    );
    final start = tester.getCenter(find.byKey(const Key('scrubber-handle')));
    final gesture = await tester.startGesture(start);
    await gesture.moveBy(const Offset(0, 40));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();
    expect(preview, isEmpty);
    expect(commits, isEmpty);
    expect(
      tester.getCenter(find.byKey(const Key('scrubber-handle'))).dy,
      closeTo(start.dy, 1),
    );
    expect(
      tester
          .getSemantics(find.bySemanticsLabel(RegExp('Timeline scrubber')))
          .flagsCollection
          .isSlider,
      isTrue,
    );
  });

  testWidgets('ineligible decades at ends are not reachable by drag', (
    tester,
  ) async {
    await tester.pumpWidget(
      _liveDial(
        stories: [
          _person('old', 1952, 'Old', 'bea'),
          _person('first', 1964, 'First', 'ada'),
          _person('last', 2004, 'Last', 'ada'),
          _person('new', 2022, 'New', 'bea'),
        ],
        focusId: 'first',
        filter: const ThreadFilter(personIds: {'ada'}),
      ),
    );
    final pill = tester.getRect(find.byKey(const Key('scrubber-pill')));
    final gesture = await tester.startGesture(
      tester.getCenter(find.byKey(const Key('scrubber-handle'))),
    );
    await gesture.moveTo(Offset(pill.center.dx, pill.top + 1));
    await tester.pump();
    expect(
      tester.getCenter(find.byKey(const Key('scrubber-handle'))).dy,
      closeTo(_tickCenter(tester, '1960s').dy, 2),
    );
    expect(
      tester.getCenter(find.byKey(const Key('scrubber-handle'))).dy,
      isNot(closeTo(_tickCenter(tester, '1950s').dy, 2)),
    );
    await gesture.up();
    await tester.pumpAndSettle();
  });

  testWidgets('drag during tap animation retargets from current chip', (
    tester,
  ) async {
    await tester.pumpWidget(_liveDial());
    await tester.tap(find.text('1950s'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));
    final mid = tester.getCenter(find.byKey(const Key('scrubber-handle'))).dy;
    final gesture = await tester.startGesture(
      tester.getCenter(find.byKey(const Key('scrubber-handle'))),
    );
    await gesture.moveBy(const Offset(0, 20));
    await tester.pump();
    await gesture.moveBy(const Offset(0, 28));
    await tester.pump();
    expect(
      tester.getCenter(find.byKey(const Key('scrubber-handle'))).dy,
      greaterThan(mid + 2),
    );
    await gesture.up();
    await tester.pumpAndSettle();
  });

  testWidgets('drag during key animation retargets from current chip', (
    tester,
  ) async {
    await tester.pumpWidget(_liveDial(focusId: 'old'));
    await tester.tap(find.byKey(const Key('scrubber-handle')));
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));
    final mid = tester.getCenter(find.byKey(const Key('scrubber-handle'))).dy;
    final gesture = await tester.startGesture(
      tester.getCenter(find.byKey(const Key('scrubber-handle'))),
    );
    await gesture.moveBy(const Offset(0, 20));
    await tester.pump();
    await gesture.moveBy(const Offset(0, 28));
    await tester.pump();
    expect(
      tester.getCenter(find.byKey(const Key('scrubber-handle'))).dy,
      greaterThan(mid + 2),
    );
    await gesture.up();
    await tester.pumpAndSettle();
  });

  testWidgets('wheel over pill moves chip one pt per scroll delta', (
    tester,
  ) async {
    await tester.pumpWidget(_liveDial());
    final start = tester.getCenter(find.byKey(const Key('scrubber-handle'))).dy;
    await _wheelOnPill(tester, const Offset(0, 20));
    expect(
      tester.getCenter(find.byKey(const Key('scrubber-handle'))).dy,
      closeTo(start + 20, 1),
    );
  });

  testWidgets('wheel snap runs 150 ms after last event then commits once', (
    tester,
  ) async {
    final commits = <String>[];
    await tester.pumpWidget(_liveDial(onCommit: commits.add));
    await _wheelOnPill(tester, const Offset(0, 20));
    await tester.pump(const Duration(milliseconds: 149));
    expect(commits, isEmpty);
    await tester.pump(const Duration(milliseconds: 1));
    await tester.pumpAndSettle();
    expect(commits, hasLength(1));
  });

  testWidgets('wheel settle uses 250 ms easeOutCubic when motion enabled', (
    tester,
  ) async {
    await tester.pumpWidget(_liveDial());
    final decade = _tickCenter(tester, '1990s').dy;
    await _wheelOnPill(tester, const Offset(0, 20));
    final wheeled = tester
        .getCenter(find.byKey(const Key('scrubber-handle')))
        .dy;
    expect(wheeled, closeTo(decade + 20, 1));
    await tester.pump(const Duration(milliseconds: 150));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 125));
    final mid = tester.getCenter(find.byKey(const Key('scrubber-handle'))).dy;
    expect(mid, lessThan(wheeled - 1));
    expect(mid, greaterThan(decade + 1));
    await tester.pump(const Duration(milliseconds: 125));
    expect(
      tester.getCenter(find.byKey(const Key('scrubber-handle'))).dy,
      closeTo(decade, 1),
    );
  });

  testWidgets('wheel over scrubber does not scroll thread', (tester) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.binding.setSurfaceSize(const Size(1280, 800));
    await tester.pumpWidget(
      _page([
        for (var year = 1960; year <= 2022; year++)
          threadStory('y$year', year, 'Y$year'),
      ], window: const Size(1280, 800)),
    );
    await tester.pumpAndSettle();
    final before = _threadPixels(tester);
    await tester.sendEventToBinding(
      PointerScrollEvent(
        position: tester.getCenter(find.byKey(const Key('time-scrubber'))),
        scrollDelta: const Offset(0, 80),
      ),
    );
    await tester.pump();
    expect(_threadPixels(tester), before);
  });

  testWidgets('ctrl wheel over pill does not move chip', (tester) async {
    await tester.pumpWidget(_liveDial());
    final start = tester.getCenter(find.byKey(const Key('scrubber-handle'))).dy;
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await _wheelOnPill(tester, const Offset(0, 40));
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    expect(
      tester.getCenter(find.byKey(const Key('scrubber-handle'))).dy,
      closeTo(start, 1),
    );
    await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
    await _wheelOnPill(tester, const Offset(0, 40));
    await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
    expect(
      tester.getCenter(find.byKey(const Key('scrubber-handle'))).dy,
      closeTo(start, 1),
    );
    await tester.pump(const Duration(milliseconds: 150));
    await tester.pumpAndSettle();
    expect(
      tester.getCenter(find.byKey(const Key('scrubber-handle'))).dy,
      closeTo(start, 1),
    );
  });

  testWidgets('reduced motion wheel settle is instant', (tester) async {
    final commits = <String>[];
    await tester.pumpWidget(
      _liveDial(disableAnimations: true, onCommit: commits.add),
    );
    final decade = _tickCenter(tester, '1990s').dy;
    await _wheelOnPill(tester, const Offset(0, 20));
    await tester.pump(const Duration(milliseconds: 150));
    await tester.pump();
    expect(commits, hasLength(1));
    expect(
      tester.getCenter(find.byKey(const Key('scrubber-handle'))).dy,
      closeTo(decade, 1),
    );
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('one decade wheel does not change preview or commit', (
    tester,
  ) async {
    final preview = <String?>[];
    final commits = <String>[];
    await tester.pumpWidget(
      _liveDial(
        stories: [threadStory('only', 1994, 'Only')],
        focusId: 'only',
        onPreview: preview.add,
        onCommit: commits.add,
      ),
    );
    final start = tester.getCenter(find.byKey(const Key('scrubber-handle')));
    await _wheelOnPill(tester, const Offset(0, 40));
    await tester.pump(const Duration(milliseconds: 150));
    await tester.pumpAndSettle();
    expect(preview, isEmpty);
    expect(commits, isEmpty);
    expect(
      tester.getCenter(find.byKey(const Key('scrubber-handle'))).dy,
      closeTo(start.dy, 1),
    );
  });

  testWidgets(
    'key during wheel debounce resets dial motion and does not double commit',
    (tester) async {
      final commits = <String>[];
      var focus = 'focus';
      await tester.pumpWidget(
        MaterialApp(
          theme: albumTheme(),
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) {
                return Column(
                  children: [
                    TextButton(
                      onPressed: () => setState(() => focus = 'old'),
                      child: const Text('move'),
                    ),
                    SizedBox(
                      width: 56,
                      height: 480,
                      child: TimeScrubber(
                        stories: [
                          threadStory('old', 1952, 'Old'),
                          threadStory('focus', 1994, 'Focus'),
                          threadStory('now', 2022, 'Now'),
                        ],
                        focusStoryId: focus,
                        vertical: true,
                        onPreview: (_) {},
                        onCommit: (id) {
                          commits.add(id);
                          setState(() => focus = id);
                        },
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      MouseRegion region() {
        return tester.widget<MouseRegion>(
          find.descendant(
            of: find.byType(TimeScrubber),
            matching: find.byWidgetPredicate(
              (widget) =>
                  widget is MouseRegion &&
                  (widget.cursor == SystemMouseCursors.grab ||
                      widget.cursor == SystemMouseCursors.grabbing),
            ),
          ),
        );
      }

      await tester.tap(find.byKey(const Key('scrubber-handle')));
      await tester.pump();
      commits.clear();
      await _wheelOnPill(tester, const Offset(0, 12));
      expect(region().cursor, SystemMouseCursors.grabbing);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      expect(commits, ['now']);
      expect(region().cursor, SystemMouseCursors.grab);
      await tester.pump(const Duration(milliseconds: 150));
      await tester.pumpAndSettle();
      expect(commits, ['now']);

      final beforeMove = tester
          .getCenter(find.byKey(const Key('scrubber-handle')))
          .dy;
      await tester.tap(find.text('move'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(
        tester.getCenter(find.byKey(const Key('scrubber-handle'))).dy,
        lessThan(beforeMove - 1),
      );
      expect(commits, ['now']);
      await tester.pump(const Duration(milliseconds: 100));
      expect(
        tester.getCenter(find.byKey(const Key('scrubber-handle'))).dy,
        closeTo(_tickCenter(tester, '1950s').dy, 1),
      );
    },
  );

  testWidgets('wheel during glide stops glide without commit', (tester) async {
    final commits = <String>[];
    await tester.pumpWidget(_liveDial(focusId: 'old', onCommit: commits.add));
    await tester.fling(
      find.byKey(const Key('scrubber-handle')),
      const Offset(0, 160),
      900,
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    await tester.pump(const Duration(milliseconds: 80));
    expect(commits, isEmpty);
    final midGlide = tester
        .getCenter(find.byKey(const Key('scrubber-handle')))
        .dy;
    await _wheelOnPill(tester, const Offset(0, 12));
    expect(commits, isEmpty);
    expect(
      tester.getCenter(find.byKey(const Key('scrubber-handle'))).dy,
      closeTo(midGlide + 12, 2),
    );
    await tester.pump(const Duration(milliseconds: 80));
    expect(
      tester.getCenter(find.byKey(const Key('scrubber-handle'))).dy,
      closeTo(midGlide + 12, 2),
    );
    expect(commits, isEmpty);
    await tester.pump(const Duration(milliseconds: 70));
    await tester.pumpAndSettle();
    expect(commits, hasLength(1));
    await _wheelOnPill(tester, const Offset(0, 12));
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 200));
  });

  testWidgets('phone bottom strip is 56pt tall at 390px width', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      _page([
        threadStory('old', 1952, 'Old'),
        threadStory('now', 2022, 'Now'),
      ], window: const Size(390, 844)),
    );
    await tester.pumpAndSettle();
    final strip = tester.getRect(find.byKey(const Key('time-scrubber')));
    expect(strip.height, closeTo(56, 0.5));
    expect(strip.width, closeTo(390, 0.5));
  });

  testWidgets(
    'phone pill is 44pt tall from 16pt left to 8pt before jump slot',
    (tester) async {
      await tester.pumpWidget(_phoneDial());
      final strip = tester.getRect(find.byType(TimeScrubber));
      final pill = tester.getRect(find.byKey(const Key('scrubber-pill')));
      expect(pill.height, closeTo(44, 0.5));
      expect(pill.left - strip.left, closeTo(16, 0.5));
      expect(strip.right - pill.right, closeTo(16 + 44 + 8, 0.5));
      expect(pill.center.dy, closeTo(strip.center.dy, 0.5));
    },
  );

  testWidgets(
    'phone centred chip is 56 by 28 stadium at pill horizontal centre',
    (tester) async {
      await tester.pumpWidget(_phoneDial());
      final pill = tester.getRect(find.byKey(const Key('scrubber-pill')));
      final chip = tester.getRect(find.byKey(const Key('scrubber-handle')));
      expect(chip.width, closeTo(56, 0.5));
      expect(chip.height, closeTo(28, 0.5));
      expect(chip.center.dx, closeTo(pill.center.dx, 0.5));
      expect(chip.center.dy, closeTo(pill.center.dy, 0.5));
      final decoration = _shapeOf(tester, 'scrubber-handle');
      expect(decoration.color, albumTerracotta);
      expect(decoration.shape, isA<StadiumBorder>());
    },
  );

  testWidgets('phone label pitch is 64pt with one 4pt dot per gap', (
    tester,
  ) async {
    await tester.pumpWidget(_phoneDial());
    final x1950 = _tickCenter(tester, '1950s').dx;
    final x1960 = _tickCenter(tester, '1960s').dx;
    expect(x1960 - x1950, closeTo(64, 0.5));
    final dots = find.byKey(const Key('scrubber-gap-dot'));
    expect(dots, findsNWidgets(7));
    expect(tester.getSize(dots.first), const Size(4, 4));
  });

  testWidgets('phone drag left brings newer decade to centre chip', (
    tester,
  ) async {
    await tester.pumpWidget(
      _livePhoneDial(
        focusId: 'old',
        stories: [
          threadStory('old', 1952, 'Old'),
          threadStory('next', 1964, 'Next'),
          threadStory('focus', 1994, 'Focus'),
          threadStory('now', 2022, 'Now'),
        ],
      ),
    );
    final pill = tester.getRect(find.byKey(const Key('scrubber-pill')));
    final chip = tester.getRect(find.byKey(const Key('scrubber-handle')));
    expect(chip.center.dx, closeTo(pill.center.dx, 0.5));
    expect(
      tester
          .widget<Text>(
            find.descendant(
              of: find.byKey(const Key('scrubber-handle')),
              matching: find.byType(Text),
            ),
          )
          .data,
      '1950s',
    );

    final gesture = await tester.startGesture(pill.center);
    await gesture.moveBy(const Offset(-20, 0));
    await tester.pump();
    await gesture.moveBy(const Offset(-44, 0));
    await tester.pump();
    expect(
      tester.getCenter(find.byKey(const Key('scrubber-handle'))).dx,
      closeTo(pill.center.dx, 0.5),
    );
    expect(
      tester
          .widget<Text>(
            find.descendant(
              of: find.byKey(const Key('scrubber-handle')),
              matching: find.byType(Text),
            ),
          )
          .data,
      '1960s',
    );
    await gesture.up();
    await tester.pumpAndSettle();
  });

  testWidgets('phone drag right brings oldest decade to centre chip', (
    tester,
  ) async {
    await tester.pumpWidget(_livePhoneDial());
    final pill = tester.getRect(find.byKey(const Key('scrubber-pill')));
    final gesture = await tester.startGesture(pill.center);
    await gesture.moveBy(const Offset(20, 0));
    await tester.pump();
    await gesture.moveBy(const Offset(64 * 8 - 20, 0));
    await tester.pump();
    expect(
      tester.getCenter(find.byKey(const Key('scrubber-handle'))).dx,
      closeTo(pill.center.dx, 0.5),
    );
    expect(_tickCenter(tester, '1950s').dx, closeTo(pill.center.dx, 1));
    expect(
      tester
          .widget<Text>(
            find.descendant(
              of: find.byKey(const Key('scrubber-handle')),
              matching: find.byType(Text),
            ),
          )
          .data,
      '1950s',
    );
    await gesture.up();
    await tester.pumpAndSettle();
  });

  testWidgets(
    'phone horizontal drag on strip does not scroll the thread at 390px',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        _page([
          threadStory('early', 1952, 'Early'),
          threadStory('middle', 1994, 'Middle'),
          threadStory('now', 2022, 'Now'),
        ], window: const Size(390, 844)),
      );
      await tester.pumpAndSettle();
      final before = _threadPixels(tester);
      final pill = tester.getRect(find.byKey(const Key('scrubber-pill')));
      final gesture = await tester.startGesture(pill.center);
      await gesture.moveBy(const Offset(-12, 0));
      await tester.pump();
      expect(_threadPixels(tester), closeTo(before, 0.5));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(_threadPixels(tester), closeTo(before, 0.5));
    },
  );

  testWidgets('phone tap on visible label animates 250ms easeInOutCubic', (
    tester,
  ) async {
    await tester.pumpWidget(
      _livePhoneDial(
        stories: [
          threadStory('old', 1952, 'Old'),
          threadStory('focus', 1994, 'Focus'),
          threadStory('mid', 2014, 'Mid'),
          threadStory('now', 2022, 'Now'),
        ],
      ),
    );
    final pill = tester.getRect(find.byKey(const Key('scrubber-pill')));
    final from = _tickCenter(tester, '2010s').dx;
    expect(from, lessThan(pill.center.dx - 1));

    await tester.tap(find.text('2010s'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 125));
    final mid = _tickCenter(tester, '2010s').dx;
    expect(mid, greaterThan(from + 1));
    expect(mid, lessThan(pill.center.dx - 1));
    expect(
      tester.getCenter(find.byKey(const Key('scrubber-handle'))).dx,
      closeTo(pill.center.dx, 0.5),
    );

    await tester.pump(const Duration(milliseconds: 125));
    expect(_tickCenter(tester, '2010s').dx, closeTo(pill.center.dx, 1));
  });

  testWidgets('phone loading shows empty horizontal pill without labels', (
    tester,
  ) async {
    await tester.pumpWidget(
      _scrubber(
        stories: const [],
        focusId: 'none',
        vertical: false,
        loading: true,
      ),
    );
    final decoration = _shapeOf(tester, 'scrubber-pill');
    expect(decoration.color, albumPillFill);
    expect(decoration.shape, isA<StadiumBorder>());
    final pill = tester.getRect(find.byKey(const Key('scrubber-pill')));
    expect(pill.height, closeTo(44, 0.5));
    expect(find.byKey(const Key('scrubber-handle')), findsNothing);
    expect(find.byKey(const Key('scrubber-gap-dot')), findsNothing);
    expect(find.text('1950s'), findsNothing);
    expect(find.byKey(const Key('scrubber-ticks')), findsNothing);
  });

  testWidgets(
    'desktop pitch at least 44 keeps moving chip off the pill centre',
    (tester) async {
      await tester.pumpWidget(
        _dial(focusId: 'old', height: _desktopPitch44Height),
      );
      final pill = tester.getRect(find.byKey(const Key('scrubber-pill')));
      final inner = pill.height - 16;
      expect(inner / 8, greaterThanOrEqualTo(44));
      expect(
        tester.getCenter(find.byKey(const Key('scrubber-handle'))).dy,
        isNot(closeTo(pill.center.dy, 2)),
      );
      expect(
        tester.getCenter(find.byKey(const Key('scrubber-handle'))).dy,
        closeTo(_tickCenter(tester, '1950s').dy, 1),
      );
    },
  );

  testWidgets('desktop pitch below 44 switches to vertical centred dial', (
    tester,
  ) async {
    await tester.pumpWidget(_fallbackDial(focusId: 'old'));
    final pill = tester.getRect(find.byKey(const Key('scrubber-pill')));
    expect((pill.height - 16) / 8, lessThan(44));
    expect(
      tester.getCenter(find.byKey(const Key('scrubber-handle'))).dy,
      closeTo(pill.center.dy, 0.5),
    );
    expect(_tickCenter(tester, '1950s').dy, closeTo(pill.center.dy, 1));
  });

  testWidgets(
    'desktop fallback keeps 48pt pill 12 from top and 12 above jump slot',
    (tester) async {
      await tester.pumpWidget(_fallbackDial());
      final column = tester.getRect(find.byType(TimeScrubber));
      final pill = tester.getRect(find.byKey(const Key('scrubber-pill')));
      expect(column.width, closeTo(56, 0.5));
      expect(pill.width, closeTo(48, 0.5));
      expect(pill.center.dx, closeTo(column.center.dx, 0.5));
      expect(pill.top - column.top, closeTo(12, 0.5));
      expect(column.bottom - pill.bottom, closeTo(12 + 44, 0.5));
      expect(pill.left - column.left, closeTo(4, 0.5));
    },
  );

  testWidgets(
    'desktop fallback chip is 44 by 28 stadium at pill vertical centre',
    (tester) async {
      await tester.pumpWidget(_fallbackDial());
      final pill = tester.getRect(find.byKey(const Key('scrubber-pill')));
      final chip = tester.getRect(find.byKey(const Key('scrubber-handle')));
      expect(chip.width, closeTo(44, 0.5));
      expect(chip.height, closeTo(28, 0.5));
      expect(chip.center.dx, closeTo(pill.center.dx, 0.5));
      expect(chip.center.dy, closeTo(pill.center.dy, 0.5));
      final decoration = _shapeOf(tester, 'scrubber-handle');
      expect(decoration.color, albumTerracotta);
      expect(decoration.shape, isA<StadiumBorder>());
    },
  );

  testWidgets('desktop fallback pitch is 44pt with one 4pt dot per gap', (
    tester,
  ) async {
    await tester.pumpWidget(_fallbackDial());
    final y1950 = _tickCenter(tester, '1950s').dy;
    final y1960 = _tickCenter(tester, '1960s').dy;
    expect(y1960 - y1950, closeTo(44, 0.5));
    final dots = find.byKey(const Key('scrubber-gap-dot'));
    expect(dots, findsNWidgets(7));
    expect(tester.getSize(dots.first), const Size(4, 4));
    expect(tester.getCenter(dots.at(0)).dy, closeTo((y1950 + y1960) / 2, 1));
  });

  testWidgets('desktop fallback drag up brings newer decade to centre chip', (
    tester,
  ) async {
    await tester.pumpWidget(
      _liveFallbackDial(
        focusId: 'old',
        stories: [
          threadStory('old', 1952, 'Old'),
          threadStory('next', 1964, 'Next'),
          threadStory('focus', 1994, 'Focus'),
          threadStory('now', 2022, 'Now'),
        ],
      ),
    );
    final pill = tester.getRect(find.byKey(const Key('scrubber-pill')));
    expect(
      tester
          .widget<Text>(
            find.descendant(
              of: find.byKey(const Key('scrubber-handle')),
              matching: find.byType(Text),
            ),
          )
          .data,
      '1950s',
    );

    final gesture = await tester.startGesture(pill.center);
    await gesture.moveBy(const Offset(0, -20));
    await tester.pump();
    await gesture.moveBy(const Offset(0, -44));
    await tester.pump();
    expect(
      tester.getCenter(find.byKey(const Key('scrubber-handle'))).dy,
      closeTo(pill.center.dy, 0.5),
    );
    expect(
      tester
          .widget<Text>(
            find.descendant(
              of: find.byKey(const Key('scrubber-handle')),
              matching: find.byType(Text),
            ),
          )
          .data,
      '1960s',
    );
    await gesture.up();
    await tester.pumpAndSettle();
  });

  testWidgets(
    'desktop fallback drag down brings oldest decade to centre chip',
    (tester) async {
      await tester.pumpWidget(_liveFallbackDial());
      final pill = tester.getRect(find.byKey(const Key('scrubber-pill')));
      final gesture = await tester.startGesture(pill.center);
      await gesture.moveBy(const Offset(0, 20));
      await tester.pump();
      await gesture.moveBy(const Offset(0, 44 * 8 - 20));
      await tester.pump();
      expect(
        tester.getCenter(find.byKey(const Key('scrubber-handle'))).dy,
        closeTo(pill.center.dy, 0.5),
      );
      expect(_tickCenter(tester, '1950s').dy, closeTo(pill.center.dy, 1));
      expect(
        tester
            .widget<Text>(
              find.descendant(
                of: find.byKey(const Key('scrubber-handle')),
                matching: find.byType(Text),
              ),
            )
            .data,
        '1950s',
      );
      await gesture.up();
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'desktop fallback tap on visible label animates 250ms easeInOutCubic',
    (tester) async {
      await tester.pumpWidget(
        _liveFallbackDial(
          stories: [
            threadStory('old', 1952, 'Old'),
            threadStory('focus', 1994, 'Focus'),
            threadStory('mid', 2014, 'Mid'),
            threadStory('now', 2022, 'Now'),
          ],
        ),
      );
      final pill = tester.getRect(find.byKey(const Key('scrubber-pill')));
      final from = _tickCenter(tester, '2010s').dy;
      expect(from, greaterThan(pill.center.dy + 1));

      await tester.tap(find.text('2010s'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 125));
      final mid = _tickCenter(tester, '2010s').dy;
      expect(mid, lessThan(from - 1));
      expect(mid, greaterThan(pill.center.dy + 1));
      expect(
        tester.getCenter(find.byKey(const Key('scrubber-handle'))).dy,
        closeTo(pill.center.dy, 0.5),
      );

      await tester.pump(const Duration(milliseconds: 125));
      expect(_tickCenter(tester, '2010s').dy, closeTo(pill.center.dy, 1));
    },
  );

  testWidgets('desktop fallback wheel moves labels one pt per scroll delta', (
    tester,
  ) async {
    await tester.pumpWidget(_liveFallbackDial());
    final start = _tickCenter(tester, '1990s').dy;
    await _wheelOnPill(tester, const Offset(0, 20));
    expect(_tickCenter(tester, '1990s').dy, closeTo(start - 20, 1));
    expect(
      tester.getCenter(find.byKey(const Key('scrubber-handle'))).dy,
      closeTo(
        tester.getRect(find.byKey(const Key('scrubber-pill'))).center.dy,
        0.5,
      ),
    );
  });

  testWidgets(
    'desktop fallback wheel snap runs 150 ms after last event then commits once',
    (tester) async {
      final commits = <String>[];
      await tester.pumpWidget(_liveFallbackDial(onCommit: commits.add));
      await _wheelOnPill(tester, const Offset(0, 20));
      await tester.pump(const Duration(milliseconds: 149));
      expect(commits, isEmpty);
      await tester.pump(const Duration(milliseconds: 1));
      await tester.pumpAndSettle();
      expect(commits, hasLength(1));
    },
  );

  testWidgets('desktop fallback ctrl and meta wheel do not move labels', (
    tester,
  ) async {
    await tester.pumpWidget(_liveFallbackDial());
    final start = _tickCenter(tester, '1990s').dy;
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await _wheelOnPill(tester, const Offset(0, 40));
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    expect(_tickCenter(tester, '1990s').dy, closeTo(start, 1));
    await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
    await _wheelOnPill(tester, const Offset(0, 40));
    await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
    expect(_tickCenter(tester, '1990s').dy, closeTo(start, 1));
  });

  testWidgets(
    'desktop fallback filters dim labels and clamp drag to eligible decades',
    (tester) async {
      await tester.pumpWidget(
        _liveFallbackDial(
          stories: [
            _person('old', 1952, 'Old', 'bea'),
            _person('first', 1964, 'First', 'ada'),
            _person('last', 2004, 'Last', 'ada'),
            _person('new', 2022, 'New', 'bea'),
          ],
          focusId: 'first',
          filter: const ThreadFilter(personIds: {'ada'}),
        ),
      );
      expect(_tickText(tester, '1950s').style?.color, albumInkDim);
      expect(_tickText(tester, '1960s').style?.color, albumMossInk);
      final pill = tester.getRect(find.byKey(const Key('scrubber-pill')));
      final gesture = await tester.startGesture(pill.center);
      await gesture.moveBy(const Offset(0, 20));
      await tester.pump();
      await gesture.moveBy(const Offset(0, 44 * 8));
      await tester.pump();
      expect(_tickCenter(tester, '1960s').dy, closeTo(pill.center.dy, 1));
      expect(
        tester
            .widget<Text>(
              find.descendant(
                of: find.byKey(const Key('scrubber-handle')),
                matching: find.byType(Text),
              ),
            )
            .data,
        '1960s',
      );
      await gesture.up();
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'desktop fallback at 200% textScaler keeps full labels without overflow',
    (tester) async {
      await tester.pumpWidget(
        _fallbackDial(textScaler: const TextScaler.linear(2)),
      );
      expect(tester.takeException(), isNull);
      for (final label in [
        '1950s',
        '1960s',
        '1970s',
        '1980s',
        '1990s',
        '2000s',
        '2010s',
        '2020s',
      ]) {
        final text = _tickText(tester, label);
        expect(text.data, label);
        expect(text.maxLines, 1);
        expect(text.softWrap, isFalse);
        expect(text.overflow, isNot(TextOverflow.ellipsis));
      }
      final pill = tester.getRect(find.byKey(const Key('scrubber-pill')));
      expect(
        tester.getCenter(find.byKey(const Key('scrubber-handle'))).dy,
        closeTo(pill.center.dy, 0.5),
      );
    },
  );

  testWidgets(
    'phone centred dial stays horizontal when desktop pitch is below 44',
    (tester) async {
      await tester.pumpWidget(_phoneDial());
      final pill = tester.getRect(find.byKey(const Key('scrubber-pill')));
      expect(pill.height, closeTo(44, 0.5));
      expect(
        tester.getCenter(find.byKey(const Key('scrubber-handle'))).dx,
        closeTo(pill.center.dx, 0.5),
      );
      final x1950 = _tickCenter(tester, '1950s').dx;
      final x1960 = _tickCenter(tester, '1960s').dx;
      expect(x1960 - x1950, closeTo(64, 0.5));
    },
  );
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

Text _tickText(WidgetTester tester, String label) {
  return tester.widget<Text>(
    find.descendant(
      of: find.byKey(const Key('scrubber-ticks')),
      matching: find.text(label),
    ),
  );
}

Offset _tickCenter(WidgetTester tester, String label) {
  return tester.getCenter(
    find.descendant(
      of: find.byKey(const Key('scrubber-ticks')),
      matching: find.text(label),
    ),
  );
}

Future<void> _wheelOnPill(WidgetTester tester, Offset delta) async {
  await tester.sendEventToBinding(
    PointerScrollEvent(
      position: tester.getCenter(find.byKey(const Key('scrubber-pill'))),
      scrollDelta: delta,
    ),
  );
  await tester.pump();
}

ShapeDecoration _shapeOf(WidgetTester tester, String key) {
  final finder = find.byKey(Key(key));
  final widget = tester.widget(finder);
  if (widget is DecoratedBox) return widget.decoration as ShapeDecoration;
  if (widget is Container) return widget.decoration! as ShapeDecoration;
  throw StateError('no shape on $key');
}

Future<TestGesture> _dragToTop(WidgetTester tester) async {
  final pill = tester.getRect(find.byKey(const Key('scrubber-pill')));
  final gesture = await tester.startGesture(
    pill.bottomCenter - const Offset(0, 4),
  );
  await gesture.moveTo(pill.topCenter + const Offset(0, 4));
  await tester.pump();
  await tester.pump();
  return gesture;
}

Future<TestGesture> _dragToBottom(WidgetTester tester) async {
  final pill = tester.getRect(find.byKey(const Key('scrubber-pill')));
  final gesture = await tester.startGesture(
    pill.topCenter + const Offset(0, 4),
  );
  await gesture.moveTo(pill.bottomCenter - const Offset(0, 4));
  await tester.pump();
  await tester.pump();
  return gesture;
}

double _threadPixels(WidgetTester tester) {
  return tester
      .state<ScrollableState>(
        find.descendant(
          of: find.byType(ThreadView),
          matching: find.byType(Scrollable),
        ),
      )
      .position
      .pixels;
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

const _desktopPitch44Height = 436.0;
const _desktopFallbackHeight = 400.0;

Widget _dial({
  List<Story>? stories,
  String focusId = 'focus',
  ThreadFilter filter = ThreadFilter.cleared,
  bool loading = false,
  TextScaler textScaler = TextScaler.noScaling,
  double height = 560,
}) {
  return _scrubber(
    stories:
        stories ??
        [
          threadStory('old', 1952, 'Old'),
          threadStory('focus', 1994, 'Focus'),
          threadStory('now', 2022, 'Now'),
        ],
    focusId: focusId,
    filter: filter,
    loading: loading,
    textScaler: textScaler,
    height: height,
  );
}

Widget _fallbackDial({
  List<Story>? stories,
  String focusId = 'focus',
  ThreadFilter filter = ThreadFilter.cleared,
  TextScaler textScaler = TextScaler.noScaling,
}) {
  return _dial(
    stories: stories,
    focusId: focusId,
    filter: filter,
    textScaler: textScaler,
    height: _desktopFallbackHeight,
  );
}

Widget _liveDial({
  List<Story>? stories,
  String focusId = 'focus',
  bool disableAnimations = false,
  ThreadFilter filter = ThreadFilter.cleared,
  ValueChanged<String?>? onPreview,
  ValueChanged<String>? onCommit,
}) {
  var focus = focusId;
  final rows =
      stories ??
      [
        threadStory('old', 1952, 'Old'),
        threadStory('focus', 1994, 'Focus'),
        threadStory('now', 2022, 'Now'),
      ];
  return MaterialApp(
    theme: albumTheme(),
    builder: (context, child) {
      return MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(disableAnimations: disableAnimations),
        child: child!,
      );
    },
    home: Scaffold(
      body: StatefulBuilder(
        builder: (context, setState) {
          return SizedBox(
            width: 56,
            height: 560,
            child: TimeScrubber(
              stories: rows,
              filter: filter,
              focusStoryId: focus,
              vertical: true,
              onPreview: onPreview ?? (_) {},
              onCommit: (id) {
                onCommit?.call(id);
                setState(() => focus = id);
              },
            ),
          );
        },
      ),
    ),
  );
}

Widget _liveFallbackDial({
  List<Story>? stories,
  String focusId = 'focus',
  ThreadFilter filter = ThreadFilter.cleared,
  ValueChanged<String>? onCommit,
}) {
  var focus = focusId;
  final rows =
      stories ??
      [
        threadStory('old', 1952, 'Old'),
        threadStory('focus', 1994, 'Focus'),
        threadStory('now', 2022, 'Now'),
      ];
  return MaterialApp(
    theme: albumTheme(),
    home: Scaffold(
      body: StatefulBuilder(
        builder: (context, setState) {
          return SizedBox(
            width: 56,
            height: _desktopFallbackHeight,
            child: TimeScrubber(
              stories: rows,
              filter: filter,
              focusStoryId: focus,
              vertical: true,
              onPreview: (_) {},
              onCommit: (id) {
                onCommit?.call(id);
                setState(() => focus = id);
              },
            ),
          );
        },
      ),
    ),
  );
}

Widget _phoneDial({
  List<Story>? stories,
  String focusId = 'focus',
  bool loading = false,
}) {
  return _scrubber(
    stories:
        stories ??
        [
          threadStory('old', 1952, 'Old'),
          threadStory('focus', 1994, 'Focus'),
          threadStory('now', 2022, 'Now'),
        ],
    focusId: focusId,
    loading: loading,
    vertical: false,
    width: 390,
  );
}

Widget _livePhoneDial({
  List<Story>? stories,
  String focusId = 'now',
  bool disableAnimations = false,
  ValueChanged<String>? onCommit,
}) {
  var focus = focusId;
  final rows =
      stories ??
      [
        threadStory('old', 1952, 'Old'),
        threadStory('focus', 1994, 'Focus'),
        threadStory('now', 2022, 'Now'),
      ];
  return MaterialApp(
    theme: albumTheme(),
    builder: (context, child) {
      return MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(disableAnimations: disableAnimations),
        child: child!,
      );
    },
    home: Scaffold(
      body: StatefulBuilder(
        builder: (context, setState) {
          return SizedBox(
            width: 390,
            height: 56,
            child: TimeScrubber(
              stories: rows,
              focusStoryId: focus,
              vertical: false,
              onPreview: (_) {},
              onCommit: (id) {
                onCommit?.call(id);
                setState(() => focus = id);
              },
            ),
          );
        },
      ),
    ),
  );
}

Widget _scrubber({
  required List<Story> stories,
  required String focusId,
  ThreadFilter filter = ThreadFilter.cleared,
  bool vertical = true,
  bool loading = false,
  TextScaler textScaler = TextScaler.noScaling,
  double? height,
  double? width,
}) {
  return MaterialApp(
    theme: albumTheme(),
    builder: (context, child) {
      return MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: textScaler),
        child: child!,
      );
    },
    home: Scaffold(
      body: SizedBox(
        width: width ?? (vertical ? 56 : 280),
        height: vertical ? (height ?? 480) : 56,
        child: TimeScrubber(
          stories: stories,
          filter: filter,
          focusStoryId: focusId,
          vertical: vertical,
          loading: loading,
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
