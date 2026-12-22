import 'dart:convert';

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
import 'package:tell_me_a_story/data/photos_api.dart';
import 'package:tell_me_a_story/data/stories_api.dart';
import 'package:tell_me_a_story/features/family_thread/decade_mosaic.dart';
import 'package:tell_me_a_story/features/family_thread/family_thread_page.dart';
import 'package:tell_me_a_story/features/family_thread/stitch_ring.dart';
import 'package:tell_me_a_story/features/family_thread/story_card.dart';
import 'package:tell_me_a_story/features/family_thread/thread_band.dart';
import 'package:tell_me_a_story/features/family_thread/thread_beat_tile.dart';
import 'package:tell_me_a_story/features/family_thread/thread_centre_sliver.dart';
import 'package:tell_me_a_story/features/family_thread/thread_photo.dart';
import 'package:tell_me_a_story/features/family_thread/thread_row_metrics.dart';
import 'package:tell_me_a_story/features/family_thread/thread_photo_cache.dart';
import 'package:tell_me_a_story/features/family_thread/thread_view.dart';
import 'package:tell_me_a_story/features/family_thread/year_chip.dart';
import 'package:tell_me_a_story/features/family_thread/year_medallion.dart';

import '../../support/family_thread_surface.dart';
import '../../support/quiet_gateways.dart';
import 'open_story_expectations.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);
  tearDown(FamilySelection.clear);

  testWidgets('opens at Browse centred on newest story', (tester) async {
    await tester.pumpWidget(
      _host([
        _story('old', 1990, 'Older'),
        _story('first', 1996, 'First'),
        _story('second', 1996, 'Second'),
        _story('new', 2004, 'Newest'),
      ]),
    );
    await tester.pumpAndSettle();

    expect(find.text('Second'), findsNothing);
    expect(find.widgetWithText(YearChip, '1996'), findsOneWidget);
    expect(find.text('Newest'), findsOneWidget);

    final tile = tester.getRect(find.widgetWithText(ThreadBeatTile, 'Newest'));
    final view = tester.getRect(find.byType(ThreadView));
    expect(tile.center.dy, closeTo(view.center.dy, 1));
  });

  testWidgets('only on-screen beats are built', (tester) async {
    final stories = [
      for (var year = 1700; year < 2000; year++)
        _story('s$year', year, 'S$year'),
    ];

    await tester.pumpWidget(_host(stories));
    await tester.pumpAndSettle();

    expect(find.text('S1700', skipOffstage: false), findsNothing);
    expect(find.text('S1999'), findsOneWidget);
  });

  testWidgets('band uses sageTint and a 2px solid terracotta spine', (
    tester,
  ) async {
    Color? bandColor;
    Color? spineColor;
    double? spineWidth;
    StrokeCap? spineCap;
    ThreadSceneBandPainter.debugOnBandStroke = (paint) {
      bandColor = paint.color;
    };
    ThreadSceneBandPainter.debugOnSpineStroke = (paint) {
      spineColor = paint.color;
      spineWidth = paint.strokeWidth;
      spineCap = paint.strokeCap;
    };
    addTearDown(() {
      ThreadSceneBandPainter.debugOnBandStroke = null;
      ThreadSceneBandPainter.debugOnSpineStroke = null;
    });

    await tester.pumpWidget(_host([_story('one', 1980, 'One')]));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('thread-scene-band')), findsOneWidget);
    final band = bandColor;
    final spine = spineColor;
    expect(band, isNotNull);
    expect(band!.r, closeTo(sageTint.r, 1e-6));
    expect(band.g, closeTo(sageTint.g, 1e-6));
    expect(band.b, closeTo(sageTint.b, 1e-6));
    expect(spine, isNotNull);
    expect(spine!.r, closeTo(albumTerracotta.r, 1e-6));
    expect(spine.g, closeTo(albumTerracotta.g, 1e-6));
    expect(spine.b, closeTo(albumTerracotta.b, 1e-6));
    expect(spineWidth, threadSpineWidth);
    expect(spineCap, StrokeCap.round);
  });

  testWidgets('list semantics label is Family Thread, N stories', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host([
        _story('1', 1980, 'One'),
        _story('2', 1990, 'Two'),
        _story('3', 2000, 'Three'),
      ]),
    );
    await tester.pumpAndSettle();

    expect(find.bySemanticsLabel('Family Thread, 3 stories'), findsOneWidget);
  });

  testWidgets('list semantics label is Family Thread, 1 story', (tester) async {
    await tester.pumpWidget(_host([_story('1', 1980, 'One')]));
    await tester.pumpAndSettle();

    expect(find.bySemanticsLabel('Family Thread, 1 story'), findsOneWidget);
  });

  testWidgets(
    'a jump from newest to oldest lands the target on the focus line',
    (tester) async {
      final stories = [
        for (var year = 1800; year <= 2000; year += 10)
          _story('s$year', year, 'S$year'),
      ];
      await tester.pumpWidget(_host(stories));
      await tester.pumpAndSettle();
      _expectCentred(tester, 'S2000');

      await tester.pumpWidget(_host(stories, focusStoryId: 's1800'));
      await tester.pumpAndSettle();

      _expectCentred(tester, 'S1800');
      expect(find.text('S2000'), findsNothing);
    },
  );

  testWidgets('density change keeps the focused beat on the focus line', (
    tester,
  ) async {
    final stories = [_story('old', 1980, 'Old'), _story('new', 2004, 'Newest')];
    await tester.pumpWidget(_host(stories, focusStoryId: 'new'));
    await tester.pumpAndSettle();
    _expectCentred(tester, 'Newest');

    await tester.pumpWidget(
      _host(stories, focusStoryId: 'new', density: FamilyThreadDensity.read),
    );
    await tester.pumpAndSettle();
    _expectCentred(tester, 'Newest');
  });

  testWidgets('one decade label sits in the 56pt landmark row', (tester) async {
    final stories = [
      _story('old', 1982, 'Old'),
      _story('mid', 1994, 'Mid'),
      _story('new', 2004, 'Newest'),
    ];
    await tester.pumpWidget(_host(stories, focusStoryId: 'mid'));
    await tester.pumpAndSettle();

    expect(find.text('1990s'), findsOneWidget);
    final label = tester.widget<Text>(find.text('1990s'));
    expect(label.style?.fontSize, 28);
    expect(label.style?.fontStyle, FontStyle.italic);
    final mark = find.byKey(const ValueKey('landmark-1990'));
    expect(tester.getSize(mark).height, 56);
    final above = tester.getRect(find.widgetWithText(ThreadBeatTile, 'Old'));
    final below = tester.getRect(find.widgetWithText(ThreadBeatTile, 'Mid'));
    expect(below.top - above.bottom, greaterThanOrEqualTo(56));
  });

  testWidgets('phone decade label and card sit in the 302 column', (
    tester,
  ) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.binding.setSurfaceSize(const Size(390, 844));
    const title = 'Summer at Cedar Creek';
    await tester.pumpWidget(
      _host(
        [_story('old', 2003, 'Older'), _story('now', 2014, title)],
        focusStoryId: 'now',
        viewport: const Size(390, 844),
      ),
    );
    await tester.pumpAndSettle();

    final view = tester.getRect(find.byType(ThreadView));
    final label = tester.getRect(find.text('2010s'));
    expect(find.text('2010s'), findsOneWidget);
    expect(label.left - view.left, closeTo(72, 1));
    expect(label.right, lessThanOrEqualTo(view.right));

    final card = tester.getRect(find.byType(StoryCard));
    expect(card.left - view.left, closeTo(72, 1));
    expect(card.width, closeTo(302, 1));
    expect(card.right, closeTo(view.right - 16, 1));
    final text = tester.widget<Text>(find.text(title));
    final painter = TextPainter(
      text: TextSpan(text: title, style: text.style),
      maxLines: text.maxLines,
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: tester.getSize(find.text(title)).width);
    expect(painter.didExceedMaxLines, isFalse);
  });

  testWidgets(
    'overview and browse stay single-side at 650 and 719 with a 24 tail',
    (tester) async {
      addTearDown(() => tester.binding.setSurfaceSize(null));
      for (final width in [650.0, 719.0]) {
        await tester.binding.setSurfaceSize(Size(width, 900));
        await tester.pumpWidget(
          _host([
            _story('old', 2003, 'Older'),
            _story('now', 2014, 'Cedar'),
          ], focusStoryId: 'now'),
        );
        await tester.pumpAndSettle();
        _expectSingleSideBrowse(tester, width);

        await tester.pumpWidget(
          _host(
            [
              _story('old', 1984, 'Older decade'),
              _story('now', 2014, 'Cedar decade'),
            ],
            focusStoryId: 'now',
            density: FamilyThreadDensity.overview,
          ),
        );
        await tester.pumpAndSettle();
        _expectSingleSideOverview(tester, width);
      }
    },
  );

  testWidgets('overview and browse alternate at a 720 thread area', (
    tester,
  ) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.binding.setSurfaceSize(const Size(720, 2000));
    await _pumpYears(tester, const [1972, 1974, 1976, 1978]);
    _expectAlternatingFromOldest(tester);
    final view = tester.getRect(find.byType(ThreadView));
    expect(view.width, 720);
    _expectInnerEdge(tester, 1972, onLeft: true, column: 282);

    await tester.pumpWidget(
      _host(
        [_story('d1980', 1984, 'Eighties'), _story('d1990', 1994, 'Nineties')],
        focusStoryId: 'd1990',
        density: FamilyThreadDensity.overview,
      ),
    );
    await tester.pumpAndSettle();
    final mosaics = find.byType(DecadeMosaic);
    expect(mosaics, findsNWidgets(2));
    final first = tester.getRect(mosaics.at(0));
    final second = tester.getRect(mosaics.at(1));
    expect(
      first.center.dx < view.center.dx,
      isNot(second.center.dx < view.center.dx),
    );
  });

  testWidgets('read stays single-side at 943 with a 24 tail', (tester) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.binding.setSurfaceSize(const Size(943, 900));
    await tester.pumpWidget(
      _host(
        [
          _story('older', 1984, 'Older'),
          _story('mid', 1996, 'Picnic', body: 'Rain', photo: 'a.jpg'),
        ],
        focusStoryId: 'mid',
        density: FamilyThreadDensity.read,
        photos: _Photos.new,
        photoCache: ThreadPhotoCache(),
        viewport: const Size(943, 900),
      ),
    );
    await tester.pumpAndSettle();
    final view = tester.getRect(find.byType(ThreadView));
    final card = tester.getRect(_expandedCardOf('Picnic'));
    expect(card.left - view.left, closeTo(72, 1));
    expect(card.right, closeTo(view.right - 24, 1));
    expect(card.width, closeTo(threadSingleSideColumn(943), 2));
  });

  testWidgets('read alternates at a 944 thread area', (tester) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.binding.setSurfaceSize(const Size(944, 900));
    await tester.pumpWidget(
      _host(
        [
          _story('older', 1984, 'Older'),
          _story('mid', 1996, 'Picnic', body: 'Rain', photo: 'a.jpg'),
        ],
        focusStoryId: 'mid',
        density: FamilyThreadDensity.read,
        photos: _Photos.new,
        photoCache: ThreadPhotoCache(),
        viewport: const Size(944, 900),
      ),
    );
    await tester.pumpAndSettle();
    final view = tester.getRect(find.byType(ThreadView));
    final card = tester.getRect(_expandedCardOf('Picnic'));
    expect(card.width, closeTo(560, 2));
    expect(card.center.dx, closeTo(view.center.dx, 2));
  });

  testWidgets(
    'landmark row is 56 before the first beat of each decade in browse and read and never takes focus',
    (tester) async {
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.binding.setSurfaceSize(const Size(800, 2000));
      final stories = [
        _story('old', 1982, 'Old'),
        _story('mid', 1994, 'Mid'),
        _story('new', 2004, 'Newest'),
      ];
      await tester.pumpWidget(_host(stories, focusStoryId: 'mid'));
      await tester.pumpAndSettle();
      _expectLandmark(tester, 1980, before: 'Old');
      _expectLandmark(tester, 1990, before: 'Mid');
      _expectLandmark(tester, 2000, before: 'Newest');
      _expectCentred(tester, 'Mid');

      await tester.pumpWidget(
        _host(stories, focusStoryId: 'mid', density: FamilyThreadDensity.read),
      );
      await tester.pumpAndSettle();
      _expectLandmark(tester, 1990, before: 'Mid');
      _expectCentred(tester, 'Mid');

      await tester.pumpWidget(
        _host(
          stories,
          focusStoryId: 'mid',
          density: FamilyThreadDensity.overview,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('landmark-1980')), findsNothing);
      expect(find.byKey(const ValueKey('landmark-1990')), findsNothing);
    },
  );

  testWidgets(
    'desktop decade landmarks sit beside the center band at 1280 by 900',
    (tester) async {
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.binding.setSurfaceSize(const Size(1280, 900));
      final stories = [
        _story('old', 1982, 'Old'),
        _story('mid', 1994, 'Mid'),
        _story('new', 2004, 'Newest'),
      ];
      await tester.pumpWidget(
        _host(stories, focusStoryId: 'mid', viewport: const Size(1280, 900)),
      );
      await tester.pumpAndSettle();

      final view = tester.getRect(find.byType(ThreadView));
      final spine = view.center.dx;
      final bandLeft = spine - threadBandLane / 2;
      final bandRight = spine + threadBandLane / 2;

      final leftSide = tester.getRect(find.text('1990s'));
      expect(leftSide.right, closeTo(bandLeft, 4));
      expect(leftSide.left, greaterThan(view.left + view.width * 0.2));
      final leftRow = tester.getRect(
        find.byKey(const ValueKey('landmark-1990')),
      );
      expect(leftSide.center.dy, closeTo(leftRow.center.dy, 2));

      final rightSide = tester.getRect(find.text('1980s'));
      expect(rightSide.left, closeTo(bandRight, 4));
      expect(rightSide.right, lessThan(view.right - view.width * 0.2));
      final rightRow = tester.getRect(
        find.byKey(const ValueKey('landmark-1980')),
      );
      expect(rightSide.center.dy, closeTo(rightRow.center.dy, 2));
    },
  );

  testWidgets('a focused card keeps its state across a re-anchor', (
    tester,
  ) async {
    final stories = [_story('old', 1980, 'Old'), _story('new', 2004, 'Newest')];
    await tester.pumpWidget(_host(stories, focusStoryId: 'new'));
    await tester.pumpAndSettle();
    final kept = tester.element(find.byKey(const ValueKey('y2004')));

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.pumpAndSettle();

    expect(tester.element(find.byKey(const ValueKey('y2004'))), same(kept));
    _expectCentred(tester, 'Old');
  });

  testWidgets('a width change under a finger does not jump, then centres', (
    tester,
  ) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.binding.setSurfaceSize(const Size(1280, 800));
    final stories = [_story('old', 1980, 'Old'), _story('new', 2004, 'Newest')];
    await tester.pumpWidget(_host(stories, focusStoryId: 'new'));
    await tester.pumpAndSettle();
    _expectCentred(tester, 'Newest');

    final gesture = await tester.startGesture(_scrollCenter(tester));
    await gesture.moveBy(const Offset(0, -40));
    await tester.pump();
    final held = _pixels(tester);

    await tester.binding.setSurfaceSize(const Size(800, 800));
    await tester.pump();

    expect(_pixels(tester), closeTo(held, 0.5));

    await gesture.up();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 150));
    expect(_pixels(tester), closeTo(held, 0.5));

    await tester.sendKeyEvent(LogicalKeyboardKey.end);
    await tester.pumpAndSettle();
    _expectCentred(tester, 'Newest');

    final before = tester
        .getSize(find.widgetWithText(ThreadBeatTile, 'Newest'))
        .height;
    await tester.pumpWidget(
      _host(
        stories,
        focusStoryId: 'new',
        animations: false,
        textScaler: const TextScaler.linear(2),
      ),
    );
    final after = tester
        .getSize(find.widgetWithText(ThreadBeatTile, 'Newest'))
        .height;
    expect(after, greaterThan(before + 1));
    await tester.pumpAndSettle();
    _expectCentred(tester, 'Newest');
  });

  testWidgets('at-rest window resize keeps the focused beat centred', (
    tester,
  ) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.binding.setSurfaceSize(const Size(1280, 800));
    const focusedTitle =
        'Harvest carried home by wagon across the north field at dusk while the '
        'family walked the lane beside the hedgerow all the way to the barn';
    const otherTitle =
        'An older story whose title also wraps across lines when the viewport '
        'narrows enough to change the card layout height';
    final stories = [
      _story('old', 1980, otherTitle),
      _story('new', 2004, focusedTitle),
    ];
    await tester.pumpWidget(_host(stories, focusStoryId: 'new'));
    await tester.pumpAndSettle();
    final before = tester
        .getSize(find.widgetWithText(ThreadBeatTile, focusedTitle))
        .height;

    for (final width in [940.0, 800.0]) {
      await tester.binding.setSurfaceSize(Size(width, 800));
      await tester.pumpAndSettle();
      _expectCentred(tester, focusedTitle);
    }

    final at800 = tester
        .getSize(find.widgetWithText(ThreadBeatTile, focusedTitle))
        .height;
    expect(at800, isNot(closeTo(before, 1)));

    await tester.binding.setSurfaceSize(const Size(1280, 800));
    await tester.pumpAndSettle();
    _expectCentred(tester, focusedTitle);
  });

  testWidgets('disarms when focus leaves its row', (tester) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.binding.setSurfaceSize(const Size(1280, 800));
    const anchorTitle = 'Harvest carried home by wagon across the north field';
    final stories = [
      _story('old', 1980, 'Old'),
      _story('new', 2004, anchorTitle),
    ];
    await tester.pumpWidget(_host(stories));
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.pumpAndSettle();
    _expectCentred(tester, 'Old');
    final before = tester
        .getSize(find.widgetWithText(ThreadBeatTile, anchorTitle))
        .height;

    await tester.binding.setSurfaceSize(const Size(500, 800));
    await tester.pumpAndSettle();

    expect(
      tester.getSize(find.widgetWithText(ThreadBeatTile, anchorTitle)).height,
      greaterThan(before + 1),
    );
    _expectCentred(tester, 'Old');

    await tester.binding.setSurfaceSize(const Size(420, 800));
    await tester.pumpAndSettle();

    expect(
      tester.getSize(find.widgetWithText(ThreadBeatTile, anchorTitle)).height,
      isNot(closeTo(before, 1)),
    );
    _expectCentred(tester, 'Old');
  });

  testWidgets(
    'focused read card stays centred when text scale changes its height',
    (tester) async {
      final stories = [
        _story(
          'a',
          1996,
          'Tractor',
          body: 'The lane was long and the tractor was older than the gate.',
        ),
      ];
      await tester.pumpWidget(
        _readHost(stories, textScaler: TextScaler.noScaling),
      );
      _expectCentred(tester, 'Tractor');
      final before = tester
          .getSize(find.widgetWithText(ThreadBeatTile, 'Tractor'))
          .height;

      await tester.pumpWidget(
        _readHost(stories, textScaler: const TextScaler.linear(2)),
      );

      final after = tester
          .getSize(find.widgetWithText(ThreadBeatTile, 'Tractor'))
          .height;
      expect(after, greaterThan(before + 1));
      _expectCentred(tester, 'Tractor');
      await tester.pump();
      _expectCentred(tester, 'Tractor');
      expect(tester.binding.hasScheduledFrame, isFalse);
    },
  );

  testWidgets('focused read card is about 560 wide at 1280 with sidebar open', (
    tester,
  ) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.binding.setSurfaceSize(const Size(1280, 900));
    await tester.pumpWidget(
      _pageHost([
        _story('older', 1984, 'Older'),
        _story('mid', 1996, 'Picnic', body: 'Rain', photo: 'a.jpg'),
      ], focusStoryId: 'mid'),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('filter-panel')), findsOneWidget);
    final width = tester.getSize(_expandedCardOf('Picnic')).width;
    expect(width, closeTo(560, 2));
    expect(_isCentred(tester, 'Picnic'), isTrue);
  });

  testWidgets(
    'full-column read expanded card fits the row with photo chips and open story',
    (tester) async {
      addTearDown(() => tester.binding.setSurfaceSize(null));
      for (final width in [660.0, 800.0, 940.0, 390.0]) {
        await tester.binding.setSurfaceSize(Size(width, 900));
        const heavyTitle =
            'A long family story title that spans multiple lines in read';
        var opened = false;
        await tester.pumpWidget(
          _host(
            [
              _story('before', 1985, 'Before'),
              _heavyReadStory('heavy', 1996, heavyTitle),
              _story('after', 1994, 'After', body: 'Next row marker.'),
            ],
            focusStoryId: 'heavy',
            density: FamilyThreadDensity.read,
            photos: _Photos.new,
            photoCache: ThreadPhotoCache(),
            onOpen: () => opened = true,
            viewport: Size(width, 900),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await _expectExpandedReadRowFits(
          tester,
          heavyTitle,
          rowId: 'heavy',
          opened: () => opened,
        );
      }
    },
  );

  testWidgets('read heavy photo card fits row with §7.1 photo cap', (
    tester,
  ) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    const heavyTitle =
        'A long family story title that spans multiple lines in read';
    final stories = [
      _story('before', 1985, 'Before'),
      _heavyReadStory('heavy', 1996, heavyTitle),
      _story('after', 1994, 'After', body: 'Next row marker.'),
    ];
    final cases =
        <({double width, double height, bool pageHost, TextScaler textScaler})>[
          (
            width: 800,
            height: 900,
            pageHost: false,
            textScaler: TextScaler.noScaling,
          ),
          (
            width: 940,
            height: 900,
            pageHost: false,
            textScaler: TextScaler.noScaling,
          ),
          (
            width: 1280,
            height: 700,
            pageHost: true,
            textScaler: TextScaler.noScaling,
          ),
          (
            width: 1280,
            height: 700,
            pageHost: true,
            textScaler: const TextScaler.linear(2),
          ),
        ];
    for (final spec in cases) {
      await tester.binding.setSurfaceSize(Size(spec.width, spec.height));
      var opened = false;
      if (spec.pageHost) {
        await tester.pumpWidget(
          _pageHost(
            stories,
            focusStoryId: 'heavy',
            textScaler: spec.textScaler,
          ),
        );
      } else {
        await tester.pumpWidget(
          _host(
            stories,
            focusStoryId: 'heavy',
            density: FamilyThreadDensity.read,
            photos: _Photos.new,
            photoCache: ThreadPhotoCache(),
            onOpen: () => opened = true,
            textScaler: spec.textScaler,
            viewport: Size(spec.width, spec.height),
          ),
        );
      }
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await _expectExpandedReadRowFits(
        tester,
        heavyTitle,
        rowId: 'heavy',
        opened: spec.pageHost ? null : () => opened,
      );
      if (spec.pageHost) {
        await tester.ensureVisible(find.byKey(const Key('open-story')));
        await tester.tap(find.byKey(const Key('open-story')));
        await tester.pump();
      }
    }
  });

  testWidgets('tall read card top-aligns when the thread area is shorter', (
    tester,
  ) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.binding.setSurfaceSize(const Size(1280, 480));
    const heavyTitle =
        'A long family story title that spans multiple lines in read';
    await tester.pumpWidget(
      _host(
        [
          _story('before', 1985, 'Before'),
          _heavyReadStory('heavy', 1996, heavyTitle),
          _story('after', 1994, 'After', body: 'Next row marker.'),
        ],
        focusStoryId: 'heavy',
        density: FamilyThreadDensity.read,
        photos: _Photos.new,
        photoCache: ThreadPhotoCache(),
        onOpen: () {},
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final view = tester.getRect(find.byType(ThreadView));
    final card = _cardRect(tester, heavyTitle, _expandedCardOf(heavyTitle));
    expect(card.height, greaterThan(view.height));
    expect(card.top, greaterThanOrEqualTo(view.top - 2));
    _expectRingWrapsCard(tester, heavyTitle);
    final openStory = find.descendant(
      of: _expandedCardOf(heavyTitle),
      matching: find.byKey(const Key('open-story')),
    );
    await tester.ensureVisible(openStory);
    expectOpenStoryButtonSelfHitTarget(tester);
  });

  testWidgets('read at 660 uses full column not a centred 560 card', (
    tester,
  ) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.binding.setSurfaceSize(const Size(660, 900));
    await tester.pumpWidget(
      _host(
        [
          _story('older', 1984, 'Older'),
          _story('mid', 1996, 'Picnic', body: 'Rain', photo: 'a.jpg'),
        ],
        focusStoryId: 'mid',
        density: FamilyThreadDensity.read,
        photos: _Photos.new,
        photoCache: ThreadPhotoCache(),
        viewport: const Size(660, 900),
      ),
    );
    await tester.pumpAndSettle();
    final column = threadSingleSideColumn(660);
    final width = tester.getSize(_expandedCardOf('Picnic')).width;
    expect(width, closeTo(column, 2));
    expect(width, isNot(closeTo(560, 2)));
    final card = tester.getRect(_expandedCardOf('Picnic'));
    final view = tester.getRect(find.byType(ThreadView));
    expect(card.left - view.left, closeTo(72, 1));
    expect(card.right, closeTo(view.right - 24, 1));
  });

  testWidgets('read at 800 uses a full-column expanded card not a side slot', (
    tester,
  ) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.binding.setSurfaceSize(const Size(800, 900));
    await tester.pumpWidget(
      _host(
        [
          _story('older', 1984, 'Older'),
          _story('mid', 1996, 'Picnic', body: 'Rain', photo: 'a.jpg'),
        ],
        focusStoryId: 'mid',
        density: FamilyThreadDensity.read,
        photos: _Photos.new,
        photoCache: ThreadPhotoCache(),
        viewport: const Size(800, 900),
      ),
    );
    await tester.pumpAndSettle();
    final column = threadSingleSideColumn(800);
    final width = tester.getSize(_expandedCardOf('Picnic')).width;
    expect(width, closeTo(column, 2));
    expect(_isCentred(tester, 'Picnic'), isTrue);
  });

  testWidgets('200% text at 390 read clears landmarks and neighbors', (
    tester,
  ) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.binding.setSurfaceSize(const Size(390, 1200));
    final stories = [
      _story('s1985', 1985, 'Before'),
      _story(
        'photo',
        1996,
        'With photo',
        body: 'The lane was long.',
        photo: 'a.jpg',
      ),
      _story(
        'quote',
        1994,
        'With quote',
        body: 'Rain on the roof and all along the lane until the light went',
      ),
    ];
    await tester.pumpWidget(
      _host(
        stories,
        focusStoryId: 'photo',
        density: FamilyThreadDensity.read,
        textScaler: const TextScaler.linear(2),
        photos: _Photos.new,
        photoCache: ThreadPhotoCache(),
        viewport: const Size(390, 1200),
      ),
    );
    await tester.pumpAndSettle();

    _expectRingWrapsCard(tester, 'With photo');
    _expectCardClearOfLandmark(tester, 'With photo', decade: 1990);
    _expectCardAboveNeighbor(tester, 'With photo', 'With quote');

    await tester.pumpWidget(
      _host(
        stories,
        focusStoryId: 'photo',
        density: FamilyThreadDensity.read,
        textScaler: const TextScaler.linear(2),
      ),
    );
    await tester.pumpAndSettle();
    _expectRingWrapsCard(tester, 'With photo');
    _expectCardAboveNeighbor(tester, 'With photo', 'With quote');

    await tester.pumpWidget(
      _host(
        stories,
        focusStoryId: 'quote',
        density: FamilyThreadDensity.read,
        textScaler: const TextScaler.linear(2),
        viewport: const Size(390, 1200),
      ),
    );
    await tester.pumpAndSettle();
    _expectRingWrapsCard(tester, 'With quote');
    expect(_compactCardOf('With photo'), findsOneWidget);

    await tester.pumpWidget(
      _host(
        stories,
        focusStoryId: 'photo',
        density: FamilyThreadDensity.read,
        textScaler: const TextScaler.linear(2),
        viewport: const Size(390, 1200),
      ),
    );
    await tester.pumpAndSettle();
    expect(_compactCardOf('With quote'), findsOneWidget);
  });

  testWidgets('1000 story jump from newest to oldest', (tester) async {
    final stories = [
      for (var i = 0; i < 1000; i++) _story('s$i', 1000 + i, 'S$i'),
    ];
    await tester.pumpWidget(_host(stories));
    final open = await _framesUntilCentred(tester, 'S999');
    expect(open.centred, isTrue);
    expect(find.text('S0', skipOffstage: false), findsNothing);

    await tester.pumpWidget(_host(stories, focusStoryId: 's0'));
    final jump = await _framesUntilCentred(tester, 'S0');
    final built = find
        .byType(ThreadBeatTile, skipOffstage: false)
        .evaluate()
        .length;
    final line =
        'P4 jumpFrames=${jump.frames} jumpMs=${jump.ms} '
        'openFrames=${open.frames} builtAfterJump=$built '
        'target=2 frames';
    debugPrint(line);
    expect(jump.centred, isTrue);
    expect(find.text('S500', skipOffstage: false), findsNothing);
    expect(built, lessThan(40));
  });

  testWidgets(
    'jump to a far year lands expanded and centred in its first frame',
    (tester) async {
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.binding.setSurfaceSize(const Size(1280, 800));
      final stories = [
        for (var year = 1900; year <= 2000; year++)
          _story('s$year', year, 'Y$year'),
      ];
      await tester.pumpWidget(_host(stories, focusStoryId: 's2000'));
      await tester.pumpAndSettle();

      await tester.pumpWidget(_host(stories, focusStoryId: 's1900'));

      _expectOnLine(tester, 'Y1900');
      expect(_card('y1900'), findsOneWidget);
      expect(_medallion('y1900'), findsNothing);
    },
  );

  testWidgets(
    'browse drag highlights 1996 without swapping the expanded card',
    (tester) async {
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.binding.setSurfaceSize(const Size(1280, 800));
      await tester.pumpWidget(
        _host([
          _story('a', 1989, 'Nineteen'),
          _story('b', 1996, 'Ninety'),
        ], focusStoryId: 'a'),
      );
      await tester.pumpAndSettle();

      await _dragUntil(tester, () {
        return _lineOutsideRow(tester, 'y1989') &&
            _closerToLine(tester, 'Ninety', 'Nineteen');
      });
      await tester.pump(const Duration(milliseconds: 150));

      expect(_card('y1989'), findsOneWidget);
      expect(_medallion('y1996'), findsOneWidget);
      final centre = _tileCenter(tester, 'Ninety');
      await tester.pump(const Duration(milliseconds: 32));
      expect(_tileCenter(tester, 'Ninety'), closeTo(centre, 0.5));
    },
  );

  testWidgets('scrubber jump uses 250ms and the next settle stays 200ms', (
    tester,
  ) async {
    var focus = 'now';
    var jump = 0;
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
                      focus = 'old';
                      jump += 1;
                    }),
                    child: const Text('jump'),
                  ),
                  Expanded(
                    child: ThreadView(
                      stories: [
                        _story('old', 1980, 'Older'),
                        _story('mid', 1996, 'Middle'),
                        _story('now', 2004, 'Newest'),
                      ],
                      focusStoryId: focus,
                      scrubberJump: jump,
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
    _expectOnLine(tester, 'Newest');

    await tester.tap(find.text('jump'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(
      (_tileCenter(tester, 'Older') -
              tester.getRect(find.byType(ThreadView)).center.dy)
          .abs(),
      greaterThan(1),
    );
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump();
    _expectOnLine(tester, 'Older');

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(
      (_tileCenter(tester, 'Middle') -
              tester.getRect(find.byType(ThreadView)).center.dy)
          .abs(),
      greaterThan(1),
    );
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pumpAndSettle();
    _expectOnLine(tester, 'Middle');
  });

  testWidgets(
    'an interrupted scrubber jump does not leak 250ms onto the next settle',
    (tester) async {
      var focus = 'now';
      var jump = 0;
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
                        focus = 'old';
                        jump += 1;
                      }),
                      child: const Text('jump'),
                    ),
                    Expanded(
                      child: ThreadView(
                        stories: [
                          _story('old', 1980, 'Older'),
                          _story('mid', 1996, 'Middle'),
                          _story('now', 2004, 'Newest'),
                        ],
                        focusStoryId: focus,
                        scrubberJump: jump,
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

      await tester.tap(find.text('jump'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 40));
      final gesture = await tester.startGesture(
        tester.getCenter(find.byType(ThreadView)),
      );
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();

      await tester.tap(find.byType(ThreadView));
      await tester.sendKeyEvent(LogicalKeyboardKey.home);
      await tester.pumpAndSettle();
      _expectOnLine(tester, 'Older');
    },
  );

  testWidgets('read settle eases heights in one 200ms ease-out', (
    tester,
  ) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.binding.setSurfaceSize(const Size(1280, 800));
    await tester.pumpWidget(
      _host(
        _readPair(),
        focusStoryId: 'old',
        density: FamilyThreadDensity.read,
      ),
    );
    await tester.pumpAndSettle();
    final from = _rowHeight(tester, 'old');
    final to = _rowHeight(tester, 'new');
    expect(from, greaterThan(to + 8));

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    final mid = _rowHeight(tester, 'old');
    expect(mid, lessThan(from - 0.5));
    expect(mid, greaterThan(to + 0.5));
    expect((from - mid) / (from - to), greaterThan(0.6));

    await _elapse(tester, 100);
    await tester.pump(const Duration(milliseconds: 32));
    _expectOnLine(tester, 'Ninety');
    expect(_rowHeight(tester, 'old'), closeTo(to, 0.5));
    expect(_rowHeight(tester, 'new'), closeTo(from, 0.5));
  });

  testWidgets('a photo keeps its state across a settle', (tester) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.binding.setSurfaceSize(const Size(1280, 1600));
    await tester.pumpWidget(
      _host(
        [
          _story('a', 1989, 'Nineteen', photo: 'a.jpg'),
          _story('b', 1996, 'Ninety', photo: 'b.jpg'),
          _story('c', 2004, 'Later', photo: 'c.jpg'),
        ],
        photos: QuietPhotos.new,
        photoCache: ThreadPhotoCache(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.pumpAndSettle();
    final photo = tester.state(_photoIn('y2004'));

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.pumpAndSettle();

    expect(tester.state(_photoIn('y2004')), same(photo));
  });

  testWidgets('no row changes height during a drag', (tester) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.binding.setSurfaceSize(const Size(1280, 800));
    await tester.pumpWidget(
      _host(
        _readPair(),
        focusStoryId: 'old',
        density: FamilyThreadDensity.read,
      ),
    );
    await tester.pumpAndSettle();
    final oldHeight = _rowHeight(tester, 'old');
    final newHeight = _rowHeight(tester, 'new');

    final gesture = await tester.startGesture(_scrollCenter(tester));
    await gesture.moveBy(const Offset(0, -80));
    await tester.pump(const Duration(milliseconds: 40));
    await gesture.moveBy(const Offset(0, -40));
    await tester.pump(const Duration(milliseconds: 150));

    expect(_rowHeight(tester, 'old'), closeTo(oldHeight, 0.5));
    expect(_rowHeight(tester, 'new'), closeTo(newHeight, 0.5));
    expect(_card('old'), findsOneWidget);
    await gesture.up();
  });

  testWidgets('releasing a drag on the same row does not jump in one frame', (
    tester,
  ) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.binding.setSurfaceSize(const Size(1280, 800));
    await tester.pumpWidget(
      _host(
        _readPair(),
        focusStoryId: 'old',
        density: FamilyThreadDensity.read,
      ),
    );
    await tester.pumpAndSettle();

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 40));

    final gesture = await tester.startGesture(_scrollCenter(tester));
    var onBeat = _lineInside(tester, 'new');
    for (var step = 0; step < 40 && !onBeat; step++) {
      await gesture.moveBy(const Offset(0, -12));
      await tester.pump();
      onBeat = _lineInside(tester, 'new');
    }
    expect(onBeat, isTrue);
    final held = _pixels(tester);

    await gesture.up();
    var previous = held;
    var previousOff =
        _tileCenter(tester, 'Ninety') -
        tester.getRect(find.byType(ThreadView)).center.dy;
    for (var frame = 0; frame < 50; frame++) {
      await tester.pump(const Duration(milliseconds: 16));
      final now = _pixels(tester);
      final line = tester.getRect(find.byType(ThreadView)).center.dy;
      final off = _tileCenter(tester, 'Ninety') - line;
      // 24px allows one frame of motion. The bug snapped 60px back to the pre-drag distance.
      // A re-anchor resets the scroll origin while the row stays on the line,
      // so a pixel step counts only when the row itself moved.
      // Re-anchor zeros the scroll offset and can close the last pixel.
      // A real snap moves the row by tens of pixels in that same frame.
      if ((off - previousOff).abs() >= 2) {
        expect(now, closeTo(previous, 24), reason: 'frame $frame');
      }
      // A 400px expand eases the tile centre by about half a frame of that change.
      expect(off, closeTo(previousOff, 96), reason: 'frame $frame row');
      previous = now;
      previousOff = off;
      if (!tester.binding.hasScheduledFrame) break;
    }
    expect(_lineInside(tester, 'new'), isTrue);
  });

  testWidgets('a drag that ends on the same row leaves that row in place', (
    tester,
  ) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.binding.setSurfaceSize(const Size(1280, 800));
    await tester.pumpWidget(
      _host(
        _readPair(),
        focusStoryId: 'old',
        density: FamilyThreadDensity.read,
      ),
    );
    await tester.pumpAndSettle();
    expect(_centreHolds(tester, 'old'), isTrue);

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 40));

    final gesture = await tester.startGesture(_scrollCenter(tester));
    var onBeat = _lineInside(tester, 'new');
    for (var step = 0; step < 40 && !onBeat; step++) {
      await gesture.moveBy(const Offset(0, -12));
      await tester.pump();
      onBeat = _lineInside(tester, 'new');
    }
    expect(onBeat, isTrue);
    await gesture.up();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 150));

    expect(_lineInside(tester, 'new'), isTrue);
  });

  testWidgets('grabbing during a settle freezes row heights', (tester) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.binding.setSurfaceSize(const Size(1280, 800));
    await tester.pumpWidget(
      _host(
        _readPair(),
        focusStoryId: 'old',
        density: FamilyThreadDensity.read,
      ),
    );
    await tester.pumpAndSettle();
    final from = _rowHeight(tester, 'old');
    final to = _rowHeight(tester, 'new');

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 40));
    final mid = _rowHeight(tester, 'old');
    expect(mid, lessThan(from - 0.5));
    expect(mid, greaterThan(to + 0.5));

    final gesture = await tester.startGesture(_scrollCenter(tester));
    await gesture.moveBy(const Offset(0, -24));
    await tester.pump();
    final frozenOld = _rowHeight(tester, 'old');
    final frozenNew = _rowHeight(tester, 'new');
    await tester.pump(const Duration(milliseconds: 160));

    expect(_rowHeight(tester, 'old'), closeTo(frozenOld, 0.5));
    expect(_rowHeight(tester, 'new'), closeTo(frozenNew, 0.5));
    var onBeat = _lineInside(tester, 'new');
    for (var step = 0; step < 40 && !onBeat; step++) {
      await gesture.moveBy(const Offset(0, -12));
      await tester.pump();
      onBeat = _lineInside(tester, 'new');
    }
    expect(onBeat, isTrue);
    expect(_rowHeight(tester, 'old'), closeTo(frozenOld, 0.5));
    expect(_rowHeight(tester, 'new'), closeTo(frozenNew, 0.5));
    await gesture.up();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 150));

    expect(_rowHeight(tester, 'old'), closeTo(frozenOld, 0.5));
    expect(_rowHeight(tester, 'new'), closeTo(frozenNew, 0.5));
  });

  testWidgets('a short drag keeps the expanded row height and does not snap', (
    tester,
  ) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.binding.setSurfaceSize(const Size(1280, 800));
    await tester.pumpWidget(
      _host(
        [
          _story(
            'old',
            1996,
            'Nineteen',
            body:
                'The lane was long and the tractor was older than the gate.\n'
                'It stayed in the yard.',
          ),
          _story('new', 1998, 'Ninety'),
        ],
        focusStoryId: 'old',
        density: FamilyThreadDensity.read,
      ),
    );
    await tester.pumpAndSettle();
    final focused = _rowHeight(tester, 'old');
    final other = _rowHeight(tester, 'new');

    final gesture = await tester.startGesture(_scrollCenter(tester));
    await gesture.moveBy(const Offset(0, -24));
    await tester.pump();
    expect(_lineInside(tester, 'old'), isTrue);
    await gesture.up();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 150));

    expect(_rowHeight(tester, 'old'), closeTo(focused, 0.5));
    expect(_rowHeight(tester, 'new'), closeTo(other, 0.5));
    expect(_card('old'), findsOneWidget);
  });

  testWidgets('reduced motion settles in one frame', (tester) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.binding.setSurfaceSize(const Size(1280, 800));
    await tester.pumpWidget(
      _host(
        _readPair(),
        focusStoryId: 'old',
        density: FamilyThreadDensity.read,
        animations: false,
      ),
    );
    await tester.pumpAndSettle();
    final expanded = _rowHeight(tester, 'old');

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();

    _expectOnLine(tester, 'Ninety');
    expect(_rowHeight(tester, 'new'), closeTo(expanded, 0.5));
    await tester.pump();
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('arrow down runs the same settle and ends expanded and centred', (
    tester,
  ) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.binding.setSurfaceSize(const Size(1280, 800));
    await tester.pumpWidget(
      _host([
        _story('a', 1989, 'Nineteen'),
        _story('b', 1996, 'Ninety'),
      ], focusStoryId: 'a'),
    );
    await tester.pumpAndSettle();

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    await _elapse(tester, 200);
    await tester.pump(const Duration(milliseconds: 16));

    _expectOnLine(tester, 'Ninety');
    expect(_card('y1996'), findsOneWidget);
    expect(_medallion('y1989'), findsOneWidget);
  });

  testWidgets('does not snap during an active drag', (tester) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.binding.setSurfaceSize(const Size(1280, 800));
    await tester.pumpWidget(
      _host([
        _story('old', 1980, 'Old'),
        _story('mid', 1996, 'Mid'),
        _story('new', 2004, 'Newest'),
      ]),
    );
    await tester.pumpAndSettle();
    final start = _pixels(tester);

    final gesture = await tester.startGesture(_scrollCenter(tester));
    await gesture.moveBy(const Offset(0, 48));
    await tester.pump();
    final held = _pixels(tester);
    await tester.pump(const Duration(milliseconds: 300));

    expect(held, isNot(closeTo(start, 8)));
    expect(_pixels(tester), closeTo(held, 0.5));
    await gesture.up();
  });

  testWidgets('one stitch ring and no frames after the settle', (tester) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.binding.setSurfaceSize(const Size(1280, 800));
    await tester.pumpWidget(
      _host([
        _story('a', 1989, 'Nineteen'),
        _story('b', 1996, 'Ninety'),
      ], focusStoryId: 'a'),
    );
    await tester.pump();
    expect(find.byType(StitchRing), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    expect(find.byType(StitchRing), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byType(StitchRing), findsOneWidget);
    expect(tester.binding.hasScheduledFrame, isTrue);

    await tester.pump(const Duration(milliseconds: 201));
    await tester.pump();
    expect(find.byType(StitchRing), findsOneWidget);
    expect(tester.binding.hasScheduledFrame, isFalse);
    await tester.pump(const Duration(milliseconds: 800));
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('no Opacity widget in the thread subtree during a settle', (
    tester,
  ) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.binding.setSurfaceSize(const Size(1280, 800));
    await tester.pumpWidget(
      _host(
        _readPair(),
        focusStoryId: 'old',
        density: FamilyThreadDensity.read,
      ),
    );
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(
      find.descendant(
        of: find.byType(ThreadView),
        matching: find.byType(Opacity),
      ),
      findsNothing,
    );
  });

  testWidgets('oldest browse beat is on the left and sides alternate from it', (
    tester,
  ) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.binding.setSurfaceSize(const Size(944, 2000));
    await _pumpYears(tester, const [1978, 1976, 1974, 1972]);
    _expectAlternatingFromOldest(tester);

    await _pumpYears(tester, const [1972, 1974, 1976, 1978]);
    _expectAlternatingFromOldest(tester);
  });

  testWidgets('at the 944 thread area row content starts 62 from the spine', (
    tester,
  ) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.binding.setSurfaceSize(const Size(944, 2000));
    await tester.pumpWidget(
      _host([
        _story('y1972', 1972, 'Barn'),
        _story('y1974', 1974, 'Creek'),
        _story('y1976', 1976, 'Market'),
        _story('y1978', 1978, 'Picnic'),
      ], focusStoryId: 'y1978'),
    );
    await tester.pumpAndSettle();

    final view = tester.getRect(find.byType(ThreadView));
    expect(view.width, 944);
    _expectInnerEdge(tester, 1972, onLeft: true);
    _expectInnerEdge(tester, 1974, onLeft: false);
  });

  testWidgets('a browse row that grows during settle ends on the focus line', (
    tester,
  ) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.binding.setSurfaceSize(const Size(599, 900));
    await tester.pumpWidget(
      _host([
        _story('a', 1989, 'Nineteen'),
        _story('b', 1996, 'Ninety'),
      ], focusStoryId: 'a'),
    );
    await tester.pumpAndSettle();
    final from = _rowHeight(tester, 'y1996');

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await _elapse(tester, 200);
    await tester.pump(const Duration(milliseconds: 32));

    final full = _rowHeight(tester, 'y1996');
    expect(full - from, greaterThanOrEqualTo(320));
    _expectOnLine(tester, 'Ninety');
  });

  testWidgets('focused browse card is upright and 280 to 360 wide', (
    tester,
  ) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    for (final width in [1280.0, 390.0]) {
      await tester.binding.setSurfaceSize(Size(width, 900));
      await tester.pumpWidget(
        _host(
          [_focusedStory()],
          focusStoryId: 'tractor',
          viewport: Size(width, 900),
        ),
      );
      await tester.pumpAndSettle();
      _expectUprightBrowseCard(tester, width);
    }
  });

  testWidgets('focused browse row is the card plus 32 at 800 and 1280', (
    tester,
  ) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    for (final width in [800.0, 1280.0]) {
      await tester.binding.setSurfaceSize(Size(width, 900));
      await tester.pumpWidget(
        _host([
          _story('a', 1989, 'Nineteen'),
          _story('b', 1996, 'Ninety'),
        ], focusStoryId: 'b'),
      );
      await tester.pumpAndSettle();
      final row = tester.getSize(find.byKey(const ValueKey('y1996')));
      final card = tester.getSize(_card('y1996'));
      // UX §2.4: card height + 16 above and below.
      expect(row.height, closeTo(card.height + 32, 1), reason: '$width');
    }
  });

  testWidgets(
    'focused card facts label omits Open story, which stays its own button',
    (tester) async {
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.binding.setSurfaceSize(const Size(1280, 900));
      var opened = false;
      await tester.pumpWidget(
        _host(
          [_focusedStory()],
          focusStoryId: 'tractor',
          onOpen: () => opened = true,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('June 1, 1996'), findsOneWidget);
      expect(find.text('Ada'), findsOneWidget);
      expect(find.text('Ames'), findsOneWidget);
      expect(find.text('Open story'), findsOneWidget);
      expect(
        find.bySemanticsLabel('1996, The new tractor, Ames, Ada'),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel('1996, The new tractor, Ames, Ada, Open story'),
        findsNothing,
      );
      expect(find.bySemanticsLabel('Ada'), findsNothing);
      expect(find.bySemanticsLabel('Ames'), findsNothing);
      expect(find.bySemanticsLabel('Open story'), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('Open story'));
      await tester.pump();
      expect(opened, isTrue);
    },
  );

  testWidgets('side ranks hold for empty, one beat, and an inserted beat', (
    tester,
  ) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.binding.setSurfaceSize(const Size(944, 800));
    await tester.pumpWidget(_host(const []));
    await tester.pumpAndSettle();
    expect(find.byType(StoryCard), findsNothing);

    await tester.pumpWidget(
      _host([_story('only', 1972, 'Only')], focusStoryId: 'only'),
    );
    await tester.pumpAndSettle();
    _expectBeatSide(tester, 1972, onLeft: true);

    await tester.pumpWidget(
      _host([
        _story('only', 1972, 'Only'),
        _story('older', 1968, 'Older'),
      ], focusStoryId: 'only'),
    );
    await tester.pumpAndSettle();
    _expectBeatSide(tester, 1968, onLeft: true);
    _expectBeatSide(tester, 1972, onLeft: false);
  });
}

Future<({int frames, int ms, bool centred})> _framesUntilCentred(
  WidgetTester tester,
  String text,
) async {
  final watch = Stopwatch()..start();
  var frames = 1;
  var centred = _isCentred(tester, text);
  while (!centred && frames < 8) {
    await tester.pump();
    frames += 1;
    centred = _isCentred(tester, text);
  }
  return (frames: frames, ms: watch.elapsedMilliseconds, centred: centred);
}

bool _isCentred(WidgetTester tester, String text) {
  final tiles = find.widgetWithText(ThreadBeatTile, text);
  if (tiles.evaluate().isEmpty) return false;
  final tile = tester.getRect(tiles);
  final view = tester.getRect(find.byType(ThreadView));
  return (tile.center.dy - view.center.dy).abs() <= 1;
}

Finder _expandedCardOf(String title) {
  return find.descendant(
    of: find.widgetWithText(ThreadBeatTile, title),
    matching: find.byKey(const Key('thread-expanded-card')),
  );
}

Finder _compactCardOf(String title) {
  return find.descendant(
    of: find.widgetWithText(ThreadBeatTile, title),
    matching: find.byKey(const Key('thread-compact-card')),
  );
}

Rect _cardRect(WidgetTester tester, String title, Finder card) {
  return tester.getRect(
    find.descendant(
      of: find.widgetWithText(ThreadBeatTile, title),
      matching: card,
    ),
  );
}

void _expectRingWrapsCard(WidgetTester tester, String title) {
  final card = _cardRect(tester, title, _expandedCardOf(title));
  final ring = tester.getRect(
    find.descendant(
      of: find.widgetWithText(ThreadBeatTile, title),
      matching: find.byType(StitchRing),
    ),
  );
  const outset = threadStitchRingOutset;
  expect(ring.left, closeTo(card.left - outset, 1));
  expect(ring.top, closeTo(card.top - outset, 1));
  expect(ring.right, closeTo(card.right + outset, 1));
  expect(ring.bottom, closeTo(card.bottom + outset, 1));
}

void _expectCardClearOfLandmark(
  WidgetTester tester,
  String title, {
  required int decade,
}) {
  final card = _cardRect(tester, title, _expandedCardOf(title));
  final mark = tester.getRect(find.byKey(ValueKey('landmark-$decade')));
  expect(mark.bottom, lessThanOrEqualTo(card.top + 1));
}

void _expectCardAboveNeighbor(WidgetTester tester, String above, String below) {
  final top = tester.getRect(find.widgetWithText(ThreadBeatTile, above));
  final bottom = tester.getRect(find.widgetWithText(ThreadBeatTile, below));
  expect(top.bottom, lessThanOrEqualTo(bottom.top + 1));
}

Future<void> _expectExpandedReadRowFits(
  WidgetTester tester,
  String title, {
  required String rowId,
  bool Function()? opened,
}) async {
  _expectRingWrapsCard(tester, title);
  final card = _cardRect(tester, title, _expandedCardOf(title));
  final row = tester.getRect(find.byKey(ValueKey(rowId)));
  expect(row.top, lessThanOrEqualTo(card.top + 1));
  expect(row.bottom, greaterThanOrEqualTo(card.bottom - 1));
  final open = tester.getRect(
    find.descendant(
      of: find.widgetWithText(ThreadBeatTile, title),
      matching: find.byKey(const Key('open-story')),
    ),
  );
  expect(card.contains(open.center), isTrue);
  expect(open.bottom, lessThanOrEqualTo(card.bottom + 1));
  expectOpenStoryButtonSelfHitTarget(tester);
  final photoHeight = tester
      .getSize(find.byKey(const Key('expanded-photo')))
      .height;
  final threadHeight = tester.getSize(find.byType(ThreadView)).height;
  final photoCap = threadHeight * threadPhotoCapFraction;
  expect(photoHeight, lessThanOrEqualTo(photoCap + 2));
  if (opened != null) {
    expect(opened(), isFalse);
    await tester.tap(find.byKey(const Key('open-story')));
    await tester.pump();
    expect(opened(), isTrue);
  }
}

Story _heavyReadStory(String id, int year, String title) => _story(
  id,
  year,
  title,
  body:
      'The summer we painted the barn left a line of quote on the card.\n'
      'Second line of the italic excerpt for the expanded read card.',
  photo: 'a.jpg',
  place: 'Grandmother\'s farm',
  people: [for (var i = 0; i < 10; i++) (id: 'p$i', name: 'Person $i')],
);

class _Photos extends QuietPhotos {
  @override
  Future<Uint8List> downloadBytes(String storagePath) async => _png;
}

final _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAIAAACQd1PeAAAADElEQVR4nGP4z8AA'
  'AAMBAQDJ/pLvAAAAAElFTkSuQmCC',
);

void _expectCentred(WidgetTester tester, String text) {
  final tile = tester.getRect(find.widgetWithText(ThreadBeatTile, text));
  final view = tester.getRect(find.byType(ThreadView));
  expect(tile.center.dy, closeTo(view.center.dy, 1));
}

Future<void> _pumpYears(WidgetTester tester, List<int> years) async {
  await tester.pumpWidget(
    _host([
      for (final year in years) _story('y$year', year, 'Y$year'),
    ], focusStoryId: 'y${years[years.length ~/ 2]}'),
  );
  await tester.pumpAndSettle();
}

void _expectAlternatingFromOldest(WidgetTester tester) {
  _expectBeatSide(tester, 1972, onLeft: true);
  _expectBeatSide(tester, 1974, onLeft: false);
  _expectBeatSide(tester, 1976, onLeft: true);
  _expectBeatSide(tester, 1978, onLeft: false);
}

void _expectBeatSide(WidgetTester tester, int year, {required bool onLeft}) {
  final tile = tester.getRect(_inRow(year, find.byType(ThreadBeatTile)));
  final view = tester.getRect(find.byType(ThreadView));
  final spine = view.center.dx;
  expect(tile.center.dx < spine, onLeft, reason: '$year');
}

void _expectInnerEdge(
  WidgetTester tester,
  int year, {
  required bool onLeft,
  double column = 394,
}) {
  final medal = tester.getRect(_inRow(year, find.byType(YearMedallion)));
  final tile = tester.getRect(_inRow(year, find.byType(ThreadBeatTile)));
  final view = tester.getRect(find.byType(ThreadView));
  final spine = view.center.dx;
  final gap = onLeft ? spine - medal.right : medal.left - spine;
  expect(gap, closeTo(62, 1), reason: '$year');
  expect(tile.width, closeTo(column, 1), reason: '$year');
}

void _expectSingleSideBrowse(WidgetTester tester, double width) {
  final view = tester.getRect(find.byType(ThreadView));
  expect(view.width, width);
  final card = tester.getRect(find.byType(StoryCard));
  expect(card.left - view.left, closeTo(72, 1), reason: '$width');
  expect(card.right, closeTo(view.right - 24, 1), reason: '$width');
  expect(
    card.width,
    closeTo(threadSingleSideColumn(width), 1),
    reason: '$width',
  );
}

void _expectSingleSideOverview(WidgetTester tester, double width) {
  final view = tester.getRect(find.byType(ThreadView));
  expect(view.width, width);
  final mosaic = tester.getRect(find.byType(DecadeMosaic).first);
  expect(mosaic.left - view.left, closeTo(72, 1), reason: '$width');
  expect(mosaic.center.dx, greaterThan(view.left + 32), reason: '$width');
}

Finder _inRow(int year, Finder matching) {
  return find.descendant(
    of: find.byKey(ValueKey('y$year')),
    matching: matching,
  );
}

void _expectLandmark(
  WidgetTester tester,
  int decade, {
  required String before,
}) {
  final mark = find.byKey(ValueKey('landmark-$decade'));
  expect(tester.getSize(mark).height, 56);
  final markRect = tester.getRect(mark);
  final beat = tester.getRect(find.widgetWithText(ThreadBeatTile, before));
  expect(markRect.bottom, lessThanOrEqualTo(beat.top + 1));
  final view = tester.getRect(find.byType(ThreadView));
  expect((markRect.center.dy - view.center.dy).abs(), greaterThan(1));
}

Widget _host(
  List<Story> stories, {
  String? focusStoryId,
  FamilyThreadDensity density = FamilyThreadDensity.browse,
  bool animations = true,
  TextScaler textScaler = TextScaler.noScaling,
  PhotosGateway Function()? photos,
  ThreadPhotoCache? photoCache,
  VoidCallback? onOpen,
  Size? viewport,
}) {
  return MaterialApp(
    theme: albumTheme(),
    builder: (context, child) {
      final media = MediaQuery.of(context);
      return MediaQuery(
        data: media.copyWith(
          disableAnimations: animations ? media.disableAnimations : true,
          textScaler: textScaler,
          size: viewport ?? media.size,
        ),
        child: child!,
      );
    },
    home: Scaffold(
      body: ThreadView(
        stories: stories,
        focusStoryId: focusStoryId,
        density: density,
        photos: photos,
        photoCache: photoCache,
        onOpen: onOpen,
      ),
    ),
  );
}

Widget _pageHost(
  List<Story> stories, {
  String? focusStoryId,
  TextScaler textScaler = TextScaler.noScaling,
}) {
  final id = focusStoryId ?? stories.last.id;
  return MaterialApp(
    theme: albumTheme(),
    builder: (context, child) {
      final media = MediaQuery.of(context);
      return MediaQuery(
        data: media.copyWith(textScaler: textScaler),
        child: child!,
      );
    },
    home: FamilyThreadPage(
      storiesApi: ThreadStories(stories, origin: stories.last),
      photosApi: _Photos(),
      familiesApi: TestFamilies([
        MemberFamily(id: 'fam-1', name: 'Ada', createdAt: DateTime.utc(2020)),
      ]),
      openStateStore: _ReadOpenStore(
        FamilyThreadOpenState(density: FamilyThreadDensity.read, storyId: id),
      ),
      currentUserId: () => 'user-1',
      live: FakeTimelineLive(),
    ),
  );
}

class _ReadOpenStore extends FamilyThreadOpenStateStore {
  _ReadOpenStore(this.state);

  final FamilyThreadOpenState state;

  @override
  Future<FamilyThreadOpenState?> read({required String familyId}) async =>
      state;

  @override
  Future<void> write({
    required String familyId,
    required FamilyThreadOpenState state,
  }) async {}

  @override
  Future<void> remove({required String familyId}) async {}
}

List<Story> _readPair() {
  return [
    _story(
      'old',
      1989,
      'Nineteen',
      body:
          'The lane was long and the tractor was older than the gate.\n'
          'It stayed in the yard.',
    ),
    _story(
      'new',
      1996,
      'Ninety',
      body:
          'Rain on the roof and a new tractor in the yard.\n'
          'It stayed in the yard.',
    ),
  ];
}

double _rowHeight(WidgetTester tester, String key) {
  return tester.getSize(find.byKey(ValueKey(key))).height;
}

double _tileCenter(WidgetTester tester, String text) {
  return tester.getRect(find.widgetWithText(ThreadBeatTile, text)).center.dy;
}

void _expectOnLine(WidgetTester tester, String text) {
  final view = tester.getRect(find.byType(ThreadView));
  expect(_tileCenter(tester, text), closeTo(view.center.dy, 0.5));
}

Finder _card(String key) {
  return find.descendant(
    of: find.byKey(ValueKey(key)),
    matching: find.byType(StoryCard),
  );
}

Finder _medallion(String key) {
  return find.descendant(
    of: find.byKey(ValueKey(key)),
    matching: find.byType(YearMedallion),
  );
}

Finder _photoIn(String key) {
  return find.descendant(
    of: find.byKey(ValueKey(key)),
    matching: find.byType(ThreadPhoto),
  );
}

Offset _scrollCenter(WidgetTester tester) {
  return tester.getCenter(find.byType(Scrollable));
}

double _pixels(WidgetTester tester) {
  return tester.state<ScrollableState>(find.byType(Scrollable)).position.pixels;
}

bool _centreHolds(WidgetTester tester, String key) {
  return find
      .descendant(
        of: find.byType(ThreadCentreSliver),
        matching: find.byKey(ValueKey(key)),
      )
      .evaluate()
      .isNotEmpty;
}

bool _lineInside(WidgetTester tester, String key) {
  final line = tester.getRect(find.byType(ThreadView)).center.dy;
  final row = tester.getRect(find.byKey(ValueKey(key)));
  return line >= row.top && line <= row.bottom;
}

bool _lineOutsideRow(WidgetTester tester, String key) {
  return !_lineInside(tester, key);
}

bool _closerToLine(WidgetTester tester, String candidate, String current) {
  final line = tester.getRect(find.byType(ThreadView)).center.dy;
  final next = (_tileCenter(tester, candidate) - line).abs();
  final held = (_tileCenter(tester, current) - line).abs();
  return next < held;
}

Future<void> _elapse(WidgetTester tester, int milliseconds) async {
  var left = milliseconds;
  while (left > 0) {
    final slice = left < 16 ? left : 16;
    await tester.pump(Duration(milliseconds: slice));
    left -= slice;
  }
}

Future<void> _dragUntil(WidgetTester tester, bool Function() done) async {
  final gesture = await tester.startGesture(_scrollCenter(tester));
  var found = false;
  for (var step = 0; step < 40 && !done(); step++) {
    await gesture.moveBy(const Offset(0, -8));
    await tester.pump(const Duration(milliseconds: 16));
    found = done();
  }
  expect(found, isTrue, reason: 'drag never reached the target beat');
  await gesture.moveBy(Offset.zero);
  await tester.pump(const Duration(milliseconds: 80));
  await gesture.up();
  await tester.pump();
}

Widget _readHost(List<Story> stories, {required TextScaler textScaler}) {
  return MaterialApp(
    theme: albumTheme(),
    builder: (context, child) {
      return MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(disableAnimations: true, textScaler: textScaler),
        child: child!,
      );
    },
    home: Scaffold(
      body: ThreadView(stories: stories, density: FamilyThreadDensity.read),
    ),
  );
}

Story _story(
  String id,
  int year,
  String title, {
  String? body,
  String? photo,
  String? place,
  List<({String id, String name})> people = const [],
}) {
  return Story(
    id: id,
    familyId: 'family',
    authorId: 'author',
    status: StoryStatus.published,
    timeframeStart: DateTime.utc(year, 6, 1),
    title: title,
    body: body,
    placeLabel: place,
    people: people,
    photoPaths: photo == null ? const [] : [photo],
    photoEditVersions: photo == null ? const [] : const [0],
  );
}

Story _focusedStory() {
  return _story(
    'tractor',
    1996,
    'The new tractor',
    body: 'Kept the letter',
    place: 'Ames',
    people: const [(id: 'ada', name: 'Ada')],
  );
}

void _expectUprightBrowseCard(WidgetTester tester, double width) {
  final card = tester.getRect(find.byType(StoryCard));
  expect(card.width, inInclusiveRange(280, 360), reason: '$width');
  if (width >= 720) expect(card.width, closeTo(360, 1));
  if (width == 390) expect(card.width, closeTo(302, 1));
  final art = tester.getRect(
    find.descendant(
      of: find.byType(StoryCard),
      matching: find.byType(AspectRatio),
    ),
  );
  final title = tester.getRect(find.text('The new tractor'));
  expect(art.bottom, lessThanOrEqualTo(title.top + 1), reason: '$width');
  expect(title.left, lessThan(art.right), reason: '$width');
  expect(art.width, closeTo(card.width, 1), reason: '$width');
  expect(art.height, closeTo(art.width * 3 / 4, 1), reason: '$width');
  expect(
    find.descendant(
      of: find.byType(StoryCard),
      matching: find.byWidgetPredicate((widget) {
        final decoration = widget is DecoratedBox ? widget.decoration : null;
        return decoration is BoxDecoration && decoration.color == albumPaleRose;
      }),
    ),
    findsOneWidget,
    reason: '$width',
  );
  final edge = tester.widget<DecoratedBox>(
    find.descendant(
      of: find.byType(StoryCard),
      matching: find.byWidgetPredicate((widget) {
        return widget is DecoratedBox &&
            widget.position == DecorationPosition.foreground;
      }),
    ),
  );
  final border = (edge.decoration as BoxDecoration).border! as Border;
  for (final side in [border.top, border.right, border.bottom, border.left]) {
    expect(side.color, albumTerracotta, reason: '$width');
    expect(side.width, 1, reason: '$width');
  }
  // UX §2.4 and §18: the dashed ring sits outside the solid border (§2.5).
  final ring = tester.getRect(find.byType(StitchRing));
  final outset = threadStitchRingOutset;
  expect(ring.left, closeTo(card.left - outset, 0.5), reason: '$width');
  expect(ring.top, closeTo(card.top - outset, 0.5), reason: '$width');
  expect(ring.right, closeTo(card.right + outset, 0.5), reason: '$width');
  expect(ring.bottom, closeTo(card.bottom + outset, 0.5), reason: '$width');
}
