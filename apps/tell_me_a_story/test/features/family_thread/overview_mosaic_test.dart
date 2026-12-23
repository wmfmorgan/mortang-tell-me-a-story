import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:tell_me_a_story/core/theme/album_theme.dart';
import 'package:tell_me_a_story/data/families_api.dart';
import 'package:tell_me_a_story/data/family_selection.dart';
import 'package:tell_me_a_story/data/family_thread_density.dart';
import 'package:tell_me_a_story/data/stories_api.dart';
import 'package:tell_me_a_story/features/family_thread/decade_mosaic.dart';
import 'package:tell_me_a_story/features/family_thread/family_thread_copy.dart';
import 'package:tell_me_a_story/features/family_thread/family_thread_page.dart';
import 'package:tell_me_a_story/features/family_thread/hollow_dot.dart';
import 'package:tell_me_a_story/features/family_thread/stitch_ring.dart';
import 'package:tell_me_a_story/features/family_thread/thread_band.dart';
import 'package:tell_me_a_story/features/family_thread/thread_beat_tile.dart';
import 'package:tell_me_a_story/features/family_thread/thread_filter.dart';
import 'package:tell_me_a_story/features/family_thread/thread_keyboard.dart';
import 'package:tell_me_a_story/features/family_thread/thread_row_metrics.dart';
import 'package:tell_me_a_story/features/family_thread/thread_view.dart';

import '../../support/family_thread_surface.dart';
import '../../support/quiet_gateways.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);
  tearDown(FamilySelection.clear);

  testWidgets(
    'alternating mosaic is 96 unfocused and 112 focused with ring and gutters',
    (tester) async {
      await _pumpOverview(tester, size: const Size(1280, 900));
      _expectMosaicSizes(
        tester,
        unfocused: threadMosaicUnfocused,
        focused: threadMosaicFocused,
      );
      _expectTerracottaRing(tester);
      _expectParchmentGutters(tester);
    },
  );

  testWidgets('single-side mosaic is 80 unfocused and 96 focused at 390', (
    tester,
  ) async {
    await _pumpOverview(tester, size: const Size(390, 844));
    _expectMosaicSizes(
      tester,
      unfocused: threadMosaicUnfocusedSingle,
      focused: threadMosaicFocusedSingle,
    );
  });

  testWidgets(
    'focused overview mosaic has a circular stitch ring at 6pt outset',
    (tester) async {
      await _pumpOverview(tester, size: const Size(1280, 900));
      final mosaic = tester.getRect(_focusedMosaic());
      final ring = tester.getRect(find.byType(StitchRing));
      const outset = threadStitchRingOutset;
      expect(find.byType(StitchRing), findsOneWidget);
      expect(ring.width, closeTo(mosaic.width + 2 * outset, 0.5));
      expect(ring.height, closeTo(mosaic.height + 2 * outset, 0.5));
      expect(ring.left, closeTo(mosaic.left - outset, 0.5));
      expect(ring.top, closeTo(mosaic.top - outset, 0.5));
      final tile = tester.getRect(_focusedTile());
      expect(ring.width, lessThan(tile.width - 8));
      expect(ring.height, lessThan(tile.height));
    },
  );

  testWidgets(
    'alternating decade labels are Newsreader 32 w400 and 36 w700 with 16pt gap',
    (tester) async {
      await _pumpOverview(tester, size: const Size(1280, 900));
      _expectDecadeType(
        tester,
        decade: 2000,
        size: 36,
        weight: FontWeight.w700,
      );
      _expectDecadeType(
        tester,
        decade: 1990,
        size: 32,
        weight: FontWeight.w400,
      );
      _expectLabelGap(tester, decade: 2000);
      _expectLabelGap(tester, decade: 1990);
      expect(tester.widget<Text>(_decadeLabel(2000)).style?.color, albumInk);
      expect(tester.widget<Text>(_decadeLabel(1990)).style?.color, albumInk);
      expect(tester.widget<Text>(_decadeLabel(1980)).style?.color, albumInkDim);
    },
  );

  testWidgets(
    'single-side decade labels are Newsreader 28 w400 and 32 w700 at 390',
    (tester) async {
      await _pumpOverview(tester, size: const Size(390, 844));
      _expectDecadeType(
        tester,
        decade: 2000,
        size: 32,
        weight: FontWeight.w700,
      );
      _expectDecadeType(
        tester,
        decade: 1990,
        size: 28,
        weight: FontWeight.w400,
      );
    },
  );

  testWidgets('count line is Source Sans 3 13pt albumInkDim', (tester) async {
    await _pumpOverview(tester, size: const Size(1280, 900));
    expect(find.text('2000s · 1 story'), findsNothing);
    expect(find.text('1 story'), findsNWidgets(2));
    expect(find.text('2 stories'), findsOneWidget);
    final count = tester.widget<Text>(
      find.descendant(of: _focusedTile(), matching: find.text('1 story')),
    );
    expect(count.style?.fontSize, 13);
    expect(count.style?.color, albumInkDim);
    expect(count.style?.fontFamily, contains('SourceSans3'));
    expect(find.bySemanticsLabel('2000s, 1 story'), findsOneWidget);
    expect(find.bySemanticsLabel('1990s, 2 stories'), findsOneWidget);
  });

  testWidgets('filtered count line reads M of N stories', (tester) async {
    await _pumpOverview(
      tester,
      size: const Size(1280, 900),
      stories: [
        for (var index = 0; index < 5; index++)
          _story(
            's$index',
            1990 + index * 2,
            'Story $index',
            person: index < 2 ? 'ada' : null,
          ),
        _story('now', 2004, 'Newest', person: 'ada'),
      ],
      filter: const ThreadFilter(personIds: {'ada'}),
    );
    expect(find.text('1990s · 2 of 5 stories'), findsNothing);
    expect(find.text('2 of 5 stories'), findsOneWidget);
    expect(find.bySemanticsLabel('1990s · 2 of 5 stories'), findsOneWidget);
  });

  testWidgets('filtered decade count uses plural stories for 1 of 1', (
    tester,
  ) async {
    await _pumpOverview(
      tester,
      size: const Size(1280, 900),
      stories: [
        _story('solo', 2002, 'Only', person: 'ada'),
        _story('other', 1994, 'Other'),
      ],
      filter: const ThreadFilter(personIds: {'ada'}),
    );
    expect(find.text('1 of 1 stories'), findsOneWidget);
    expect(find.text('1 of 1 story'), findsNothing);
    expect(find.bySemanticsLabel('2000s · 1 of 1 stories'), findsOneWidget);
  });

  testWidgets(
    'Browse the decade link shows only on the focused decade and opens Browse',
    (tester) async {
      await _pumpOverview(tester, size: const Size(1280, 900));
      expect(find.text('Browse the 2000s'), findsOneWidget);
      expect(find.text('Browse the 1990s'), findsNothing);
      expect(find.text('Browse the 1980s'), findsNothing);
      final button = tester.widget<TextButton>(
        find.byKey(const Key('browse-decade')),
      );
      final linkStyle = button.style!.textStyle!.resolve({})!;
      expect(linkStyle.fontSize, 13);
      expect(linkStyle.fontWeight, FontWeight.w600);
      expect(button.style!.foregroundColor!.resolve({}), albumTerracotta);
      expect(linkStyle.fontFamily, contains('SourceSans3'));
      expect(
        tester.getSize(find.byKey(const Key('browse-decade'))).height,
        greaterThanOrEqualTo(44),
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('browse-decade')),
          matching: find.byType(ExcludeSemantics),
        ),
        findsWidgets,
      );
      expect(find.bySemanticsLabel('Browse the 2000s'), findsOneWidget);

      await tester.tap(find.byKey(const Key('browse-decade')));
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('Showing Browse'), findsOneWidget);
      expect(find.text('Newest'), findsOneWidget);
    },
  );

  testWidgets('Browse link is tab-focusable after the thread with a ring', (
    tester,
  ) async {
    await _pumpOverview(tester, size: const Size(1280, 900));
    expect(_threadFocused(tester), isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    final button = tester.widget<TextButton>(
      find.byKey(const Key('browse-decade')),
    );
    expect(button.focusNode!.hasPrimaryFocus, isTrue);
    final ring = tester.widget<Container>(
      find.byKey(const Key('browse-decade-ring')),
    );
    final border = (ring.decoration! as BoxDecoration).border! as Border;
    expect(ring.padding, const EdgeInsets.all(2));
    expect(border.top.width, 2);
    expect(border.top.color, albumTerracotta);
  });

  testWidgets('caption is Literata 13pt italic albumInkDim', (tester) async {
    await _pumpOverview(tester, size: const Size(1280, 900));
    final caption = tester.widget<Text>(
      find.text('Ada · stories carried down the years'),
    );
    expect(caption.style?.fontSize, 13);
    expect(caption.style?.fontStyle, FontStyle.italic);
    expect(caption.style?.color, albumInkDim);
    expect(caption.style?.fontFamily, contains('Literata'));
    expect(caption.textAlign, TextAlign.center);

    await _pumpOverview(tester, size: const Size(390, 844));
    final phone = tester.widget<Text>(
      find.text('Ada · stories carried down the years'),
    );
    expect(phone.textAlign, TextAlign.start);
    final view = tester.getRect(find.byType(ThreadView));
    final text = tester.getRect(
      find.text('Ada · stories carried down the years'),
    );
    expect(text.left - view.left, closeTo(threadContentLead, 2));
  });

  testWidgets(
    'Overview caption scrolls below the last beat and clears focused mosaics',
    (tester) async {
      await _pumpOverview(tester, size: const Size(1280, 900));
      expect(
        find.descendant(
          of: _threadScrollable(),
          matching: find.text('Ada · stories carried down the years'),
        ),
        findsOneWidget,
      );
      final lastBeat = tester.getRect(
        find
            .descendant(
              of: _tileWithDecade('2000s'),
              matching: find.byType(DecadeMosaic),
            )
            .first,
      );
      final caption = tester.getRect(
        find.text('Ada · stories carried down the years'),
      );
      expect(caption.top, greaterThanOrEqualTo(lastBeat.bottom - 1));

      await _dragOneRow(tester);
      await tester.pumpAndSettle();
      final focusedMosaic = tester.getRect(_focusedMosaic());
      final captionAfter = tester.getRect(
        find.text('Ada · stories carried down the years'),
      );
      expect(captionAfter.top, greaterThan(focusedMosaic.bottom - 1));
    },
  );

  testWidgets('Browse link aligns with decade column on alternating sides', (
    tester,
  ) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.binding.setSurfaceSize(const Size(1280, 900));
    await tester.pumpWidget(_overviewThread(focusStoryId: 'new'));
    await tester.pumpAndSettle();
    final rightRows = tester.widgetList<Row>(
      find.descendant(
        of: find.byKey(const Key('browse-decade')),
        matching: find.byType(Row),
      ),
    );
    expect(rightRows.first.mainAxisAlignment, MainAxisAlignment.end);
    final rightButton = tester.widget<TextButton>(
      find.byKey(const Key('browse-decade')),
    );
    expect(
      rightButton.style?.padding?.resolve({}),
      const EdgeInsets.symmetric(horizontal: 8),
    );

    await tester.pumpWidget(_overviewThread(focusStoryId: 'mid-a'));
    await tester.pumpAndSettle();
    expect(find.text('Browse the 1990s'), findsOneWidget);
    final leftButton = tester.widget<TextButton>(
      find.byKey(const Key('browse-decade')),
    );
    expect(leftButton.style?.padding?.resolve({}), EdgeInsets.zero);
    final leftRows = tester.widgetList<Row>(
      find.descendant(
        of: find.byKey(const Key('browse-decade')),
        matching: find.byType(Row),
      ),
    );
    expect(leftRows.first.mainAxisAlignment, MainAxisAlignment.start);

    await tester.binding.setSurfaceSize(const Size(390, 844));
    await tester.pumpWidget(_overviewThread(focusStoryId: 'new'));
    await tester.pumpAndSettle();
    final phoneButton = tester.widget<TextButton>(
      find.byKey(const Key('browse-decade')),
    );
    expect(phoneButton.style?.padding?.resolve({}), EdgeInsets.zero);
  });

  testWidgets('focused decade semantics update when focus moves', (
    tester,
  ) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.binding.setSurfaceSize(const Size(1280, 900));
    await tester.pumpWidget(
      MaterialApp(
        theme: albumTheme(),
        home: Scaffold(
          body: ThreadView(
            stories: _decades(),
            density: FamilyThreadDensity.overview,
            overviewFamilyName: 'Ada',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.pumpAndSettle();
    expectOnFocusLine(tester, '1990s');
    expect(find.bySemanticsLabel('Focused 2000s, 1 story'), findsNothing);
    expect(find.bySemanticsLabel('Focused 1990s, 2 stories'), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Focused 1990s, 2 stories'), findsNothing);
    expect(find.bySemanticsLabel('Focused 1980s, 1 story'), findsOneWidget);
  });

  testWidgets('tapping an unfocused decade updates Focused announcement', (
    tester,
  ) async {
    await _pumpOverview(tester, size: const Size(1280, 900));
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Focused 1980s, 1 story'), findsOneWidget);

    await tester.tap(
      find.descendant(
        of: find.widgetWithText(ThreadBeatTile, '1990s'),
        matching: find.byType(DecadeMosaic),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.bySemanticsLabel('Focused 1980s, 1 story'), findsNothing);
    expect(find.bySemanticsLabel('Focused 1990s, 2 stories'), findsOneWidget);
    expect(find.text('Browse the 1990s'), findsOneWidget);
  });

  testWidgets(
    '390 Overview Home and End put first and last beats on the focus line',
    (tester) async {
      await _pumpOverview(tester, size: const Size(390, 844));
      expectOnFocusLine(tester, '2000s');

      await tester.sendKeyEvent(LogicalKeyboardKey.home);
      await tester.pumpAndSettle();
      expectOnFocusLine(tester, '1980s');

      await tester.sendKeyEvent(LogicalKeyboardKey.end);
      await tester.pumpAndSettle();
      expectOnFocusLine(tester, '2000s');
    },
  );

  testWidgets(
    '200% text at 390 Overview keeps mosaic sizes and Browse target',
    (tester) async {
      await _pumpOverview(
        tester,
        size: const Size(390, 1600),
        textScaler: const TextScaler.linear(2),
      );
      expect(tester.takeException(), isNull);
      _expectMosaicSizes(
        tester,
        unfocused: threadMosaicUnfocusedSingle,
        focused: threadMosaicFocusedSingle,
      );
      expect(
        tester.getSize(find.byKey(const Key('browse-decade'))).height,
        greaterThanOrEqualTo(44),
      );
    },
  );

  testWidgets('overview row has 16pt vertical padding at 1280 and 390', (
    tester,
  ) async {
    for (final size in [const Size(1280, 900), const Size(390, 844)]) {
      await _pumpOverview(tester, size: size);
      for (final decade in ['1980s', '1990s', '2000s']) {
        _expectOverviewPad(tester, decade);
      }
    }
  });

  testWidgets('neighbouring overview decades are 32pt apart at 1280 and 390', (
    tester,
  ) async {
    for (final size in [const Size(1280, 900), const Size(390, 844)]) {
      await _pumpOverview(tester, size: size);
      _expectNeighbourGaps(tester, 32);
    }
  });

  testWidgets('unfocused overview row is 128 at 1280', (tester) async {
    await _pumpOverview(tester, size: const Size(1280, 900));
    expect(tester.getSize(_tileWithDecade('1980s')).height, 128);
    expect(tester.getSize(_tileWithDecade('1990s')).height, 128);
  });

  testWidgets('focused overview row is 158 at 1280', (tester) async {
    await _pumpOverview(tester, size: const Size(1280, 900));
    expect(tester.getSize(_focusedTile()).height, 158);
  });

  testWidgets('unfocused overview row is 112 at 390', (tester) async {
    await _pumpOverview(tester, size: const Size(390, 844));
    expect(tester.getSize(_tileWithDecade('1980s')).height, 112);
    expect(tester.getSize(_tileWithDecade('1990s')).height, 112);
  });

  testWidgets('focused overview row is 153 at 390', (tester) async {
    await _pumpOverview(tester, size: const Size(390, 844));
    expect(tester.getSize(_focusedTile()).height, 153);
  });

  testWidgets('hollow overview decade is 76 at 1280 and 390', (tester) async {
    final stories = [
      _story('eight', 1984, 'Eighties'),
      _story('nine', 1994, 'Matched', person: 'ada'),
      _story('now', 2004, 'Newest', person: 'ada'),
    ];
    for (final size in [const Size(1280, 900), const Size(390, 844)]) {
      await _pumpOverview(
        tester,
        size: size,
        stories: stories,
        filter: const ThreadFilter(personIds: {'ada'}),
      );
      expect(tester.getSize(_tileWithDecade('1980s')).height, 76);
      _expectHollowOverviewPad(tester, '1980s');
    }
  });

  testWidgets('overview nominal pitch stays 104', (tester) async {
    expect(threadPitchOverview, 104);
  });

  testWidgets('overview caption keeps 30pt top padding', (tester) async {
    await _pumpOverview(tester, size: const Size(1280, 900));
    final last = tester.getRect(_tileWithDecade('2000s'));
    final caption = tester.getRect(
      find.text('Ada · stories carried down the years'),
    );
    expect(caption.top - last.bottom, 30);
  });

  testWidgets('200% text at 390 Overview rows do not overlap', (tester) async {
    await _pumpOverview(
      tester,
      size: const Size(390, 1600),
      textScaler: const TextScaler.linear(2),
    );
    expect(tester.takeException(), isNull);
    _expectNeighbourGaps(tester, 32);
    final tiles = _overviewTilesByTop(tester);
    for (var i = 0; i < tiles.length - 1; i++) {
      final current = tester.getRect(tiles[i]);
      final next = tester.getRect(tiles[i + 1]);
      expect(next.top, greaterThanOrEqualTo(current.bottom));
      expect(
        _overviewContent(
          tester,
          tiles[i],
        ).overlaps(_overviewContent(tester, tiles[i + 1])),
        isFalse,
      );
    }
  });

  testWidgets('DecadeMosaic uses the diameter it is given', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: albumTheme(),
        home: const Scaffold(
          body: DecadeMosaic(
            stories: [],
            filter: ThreadFilter.cleared,
            diameter: 80,
          ),
        ),
      ),
    );
    expect(tester.getSize(find.byType(DecadeMosaic)), const Size(80, 80));
  });
}

Future<void> _dragOneRow(
  WidgetTester tester, {
  Offset delta = threadOneRowDrag,
}) async {
  final scroll = _threadScrollable();
  final gesture = await tester.startGesture(tester.getCenter(scroll));
  await gesture.moveBy(delta);
  await tester.pump(const Duration(milliseconds: 70));
  await gesture.moveBy(Offset(0, delta.dy.sign));
  await tester.pump(const Duration(milliseconds: 70));
  await gesture.up();
  await tester.pumpAndSettle();
}

Finder _threadScrollable() {
  final inView = find.descendant(
    of: find.byType(ThreadView),
    matching: find.byType(Scrollable),
  );
  return inView.evaluate().isEmpty ? find.byType(Scrollable) : inView;
}

Future<void> _pumpOverview(
  WidgetTester tester, {
  required Size size,
  List<Story>? stories,
  ThreadFilter filter = ThreadFilter.cleared,
  TextScaler textScaler = TextScaler.noScaling,
}) async {
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.binding.setSurfaceSize(size);
  await tester.pumpWidget(
    MaterialApp(
      theme: albumTheme(),
      builder: (context, child) {
        final data = MediaQuery.of(context);
        return MediaQuery(
          data: data.copyWith(textScaler: textScaler),
          child: child ?? const SizedBox.shrink(),
        );
      },
      home: FamilyThreadPage(
        storiesApi: ThreadStories(stories ?? _decades()),
        familiesApi: _families,
        currentUserId: () => 'user-1',
        live: FakeTimelineLive(),
        initialFilter: filter,
      ),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.text(FamilyThreadCopy.overview));
  await tester.pumpAndSettle();
}

Widget _overviewThread({String? focusStoryId}) {
  return MaterialApp(
    theme: albumTheme(),
    home: Scaffold(
      body: ThreadView(
        stories: _decades(),
        density: FamilyThreadDensity.overview,
        overviewFamilyName: 'Ada',
        focusStoryId: focusStoryId,
        onBeat: (_, {required bool focused}) {},
      ),
    ),
  );
}

Finder _tileWithDecade(String decade) {
  return find.ancestor(
    of: find.descendant(
      of: find.byType(ThreadBeatTile),
      matching: find.text(decade),
    ),
    matching: find.byType(ThreadBeatTile),
  );
}

List<Story> _decades() {
  return [
    _story('old', 1982, 'Old'),
    _story('mid-a', 1994, 'Reed'),
    _story('mid-b', 1996, 'Quill'),
    _story('new', 2004, 'Newest'),
  ];
}

void _expectMosaicSizes(
  WidgetTester tester, {
  required double unfocused,
  required double focused,
}) {
  expect(tester.getSize(_focusedMosaic()), Size(focused, focused));
  final mosaics = find.byType(DecadeMosaic);
  expect(mosaics, findsNWidgets(3));
  for (var i = 0; i < 3; i++) {
    final size = tester.getSize(mosaics.at(i));
    if (size == Size(focused, focused)) continue;
    expect(size, Size(unfocused, unfocused));
  }
}

void _expectTerracottaRing(WidgetTester tester) {
  final box = tester.widget<DecoratedBox>(
    find
        .descendant(of: _focusedMosaic(), matching: find.byType(DecoratedBox))
        .first,
  );
  final decoration = box.decoration as BoxDecoration;
  expect(decoration.shape, BoxShape.circle);
  expect(decoration.border?.top.color, albumTerracotta);
  expect(decoration.border?.top.width, 2);
}

void _expectParchmentGutters(WidgetTester tester) {
  final mosaic = find.descendant(
    of: find.widgetWithText(ThreadBeatTile, '1990s'),
    matching: find.byType(DecadeMosaic),
  );
  final tiles = find.descendant(
    of: mosaic,
    matching: find.byKey(const Key('decade-mosaic-tile')),
  );
  expect(tiles, findsNWidgets(2));
  final left = tester.getRect(tiles.at(0));
  final right = tester.getRect(tiles.at(1));
  expect(right.left - left.right, closeTo(2, 0.5));
  final gutter = find.descendant(
    of: mosaic,
    matching: find.byWidgetPredicate(
      (widget) => widget is ColoredBox && widget.color == albumParchment,
    ),
  );
  expect(gutter, findsWidgets);
}

Finder _decadeLabel(int decade) {
  return find.descendant(
    of: find.byType(ThreadBeatTile),
    matching: find.text('${decade}s'),
  );
}

void _expectDecadeType(
  WidgetTester tester, {
  required int decade,
  required double size,
  required FontWeight weight,
}) {
  final text = tester.widget<Text>(_decadeLabel(decade));
  expect(text.style?.fontSize, size);
  expect(text.style?.fontWeight, weight);
  expect(text.style?.fontFamily, contains('Newsreader'));
}

void _expectLabelGap(WidgetTester tester, {required int decade}) {
  final tile = find.widgetWithText(ThreadBeatTile, '${decade}s');
  final mosaic = tester.getRect(
    find.descendant(of: tile, matching: find.byType(DecadeMosaic)),
  );
  final label = tester.getRect(_decadeLabel(decade));
  final gap = label.left >= mosaic.right
      ? label.left - mosaic.right
      : mosaic.left - label.right;
  expect(gap, closeTo(threadMosaicLabelGap, 1));
}

Finder _focusedMosaic() {
  return find.descendant(
    of: find.widgetWithText(ThreadBeatTile, '2000s'),
    matching: find.byType(DecadeMosaic),
  );
}

Finder _focusedTile() {
  return find.widgetWithText(ThreadBeatTile, '2000s');
}

void _expectOverviewPad(WidgetTester tester, String decade) {
  final tile = tester.getRect(_tileWithDecade(decade));
  final content = _overviewContent(tester, _tileWithDecade(decade));
  expect(content.top - tile.top, 16);
  expect(tile.bottom - content.bottom, 16);
}

void _expectHollowOverviewPad(WidgetTester tester, String decade) {
  final tileFinder = _tileWithDecade(decade);
  final tile = tester.getRect(tileFinder);
  final content = tester.getRect(
    find.descendant(of: tileFinder, matching: find.byType(ConstrainedBox)),
  );
  expect(content.height, 44);
  expect(content.top - tile.top, 16);
  expect(tile.bottom - content.bottom, 16);
}

void _expectNeighbourGaps(WidgetTester tester, double gap) {
  final tiles = _overviewTilesByTop(tester);
  expect(tiles.length, greaterThan(1));
  for (var i = 0; i < tiles.length - 1; i++) {
    final current = _overviewContent(tester, tiles[i]);
    final next = _overviewContent(tester, tiles[i + 1]);
    expect(next.top - current.bottom, gap);
  }
}

List<Finder> _overviewTilesByTop(WidgetTester tester) {
  final tiles = find.byType(ThreadBeatTile);
  final ordered = [
    for (var i = 0; i < tiles.evaluate().length; i++) tiles.at(i),
  ];
  ordered.sort(
    (a, b) => tester.getTopLeft(a).dy.compareTo(tester.getTopLeft(b).dy),
  );
  return ordered;
}

Rect _overviewContent(WidgetTester tester, Finder tile) {
  Rect? union;
  void add(Finder finder) {
    for (var i = 0; i < finder.evaluate().length; i++) {
      final rect = tester.getRect(finder.at(i));
      union = union == null ? rect : union!.expandToInclude(rect);
    }
  }

  add(find.descendant(of: tile, matching: find.byType(DecadeMosaic)));
  add(find.descendant(of: tile, matching: find.byType(HollowDot)));
  add(find.descendant(of: tile, matching: find.byType(Text)));
  add(
    find.descendant(
      of: tile,
      matching: find.byKey(const Key('browse-decade-ring')),
    ),
  );
  return union!;
}

bool _threadFocused(WidgetTester tester) {
  return tester
      .widget<Focus>(
        find.descendant(
          of: find.byType(ThreadKeyboard),
          matching: find.byWidgetPredicate(
            (widget) => widget is Focus && widget.autofocus,
          ),
        ),
      )
      .focusNode!
      .hasPrimaryFocus;
}

Story _story(String id, int year, String title, {String? person}) {
  return Story(
    id: id,
    familyId: 'fam-1',
    authorId: 'author',
    status: StoryStatus.published,
    timeframeStart: DateTime.utc(year, 6, 1),
    datePrecision: StoryDatePrecision.year,
    title: title,
    personIds: person == null ? const [] : [person],
  );
}

final _families = TestFamilies([
  MemberFamily(id: 'fam-1', name: 'Ada', createdAt: DateTime.utc(2020)),
]);
