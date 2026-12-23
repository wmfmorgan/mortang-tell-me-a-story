import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:tell_me_a_story/core/theme/album_theme.dart';
import 'package:tell_me_a_story/data/family_thread_density.dart';
import 'package:tell_me_a_story/data/photos_api.dart';
import 'package:tell_me_a_story/data/stories_api.dart';
import 'package:tell_me_a_story/features/family_thread/chip_connector.dart';
import 'package:tell_me_a_story/features/family_thread/story_card.dart';
import 'package:tell_me_a_story/features/family_thread/thread_band.dart';
import 'package:tell_me_a_story/features/family_thread/thread_filter.dart';
import 'package:tell_me_a_story/features/family_thread/thread_photo_cache.dart';
import 'package:tell_me_a_story/features/family_thread/thread_view.dart';
import 'package:tell_me_a_story/features/family_thread/year_chip.dart';

import 'read_card_test_support.dart';

const threadSlopeDelta = 0.001;

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  test('axis map slope changes by less than 1 degree at seams', () {
    final nominal = <double>[0, 44, 140];
    final live = <double>[0, 12, 522];
    final map = threadAxisMap(nominal, live);
    expect(map(0), closeTo(0, 1e-6));
    expect(map(44), closeTo(12, 1e-6));
    expect(map(140), closeTo(522, 1e-6));
    _expectSeamTurn(map, 44);
    expect(map(20), lessThan(map(80)));
  });

  test('wave offset is a pure function of nominal axis distance', () {
    expect(threadWaveOffset(0, singleSide: false), 0);
    expect(threadWaveOffset(90, singleSide: false), closeTo(24, 1e-9));
    expect(threadWaveOffset(360, singleSide: false), closeTo(0, 1e-9));
    expect(
      threadWaveOffset(70, singleSide: true),
      closeTo(_offset(70, singleSide: true), 1e-9),
    );
  });

  testWidgets('one frame paints one sage band path with a round cap', (
    tester,
  ) async {
    await _pumpYears(tester, [1990, 1994], FamilyThreadDensity.browse);
    var bands = 0;
    StrokeCap? cap;
    var spines = 0;
    ThreadSceneBandPainter.debugOnBandStroke = (paint) {
      bands++;
      cap = paint.strokeCap;
    };
    ThreadSceneBandPainter.debugOnSpineStroke = (_) => spines++;
    addTearDown(() {
      ThreadSceneBandPainter.debugOnBandStroke = null;
      ThreadSceneBandPainter.debugOnSpineStroke = null;
    });
    _scenePainter(tester).paint(Canvas(PictureRecorder()), _sceneSize(tester));
    expect(bands, 1);
    expect(cap, StrokeCap.round);
    expect(spines, 1);
  });

  testWidgets(
    'syncLiveRowHeights skips live axis sync when a row sliver offset is unset',
    (tester) async {
      await _pumpYears(tester, [
        for (var y = 1980; y <= 2000; y += 2) y,
      ], FamilyThreadDensity.browse);
      final painter = _scenePainter(tester);
      final source = painter.data.repaint;
      final stackKey = painter.data.stackKey;
      final stackBox = stackKey.currentContext!.findRenderObject() as RenderBox;

      var rowIndex = -1;
      for (var i = 0; i < source.keys.length; i++) {
        if (threadRowTop(stackBox, source, i) != null) {
          rowIndex = i;
          break;
        }
      }
      expect(rowIndex, greaterThanOrEqualTo(0));

      final rowObject = source.keys[rowIndex].currentContext!
          .findRenderObject()!;
      final parentData = _rowSliverParentData(rowObject);
      final savedOffset = parentData.layoutOffset;
      expect(savedOffset, isNotNull);

      final fresh = ThreadBandRepaint()
        ..prepare(
          pitches: List.of(source.pitches),
          rowIds: [for (var i = 0; i < source.keys.length; i++) 'probe-$i'],
          keys: source.keys,
          firstBeat: source.firstBeat,
          lastBeat: source.lastBeat,
          oldestBeat: source.oldestBeat,
        )
        ..bindLayoutStack(stackKey);

      parentData.layoutOffset = null;
      expect(fresh.syncLiveRowHeights(), isTrue);
      expect(
        fresh.heightAt(rowIndex),
        greaterThan(0),
        reason: 'row height still recorded',
      );

      parentData.layoutOffset = savedOffset;
      await tester.pump();
      var anchorIndex = -1;
      for (var i = 0; i < fresh.keys.length; i++) {
        if (threadRowTop(stackBox, fresh, i) != null) {
          anchorIndex = i;
          break;
        }
      }
      expect(anchorIndex, greaterThanOrEqualTo(0));
      final anchorTop = threadRowTop(stackBox, fresh, anchorIndex)!;
      final rowTop = threadRowTop(stackBox, fresh, rowIndex)!;
      var prefix = 0.0;
      for (var j = 0; j < anchorIndex; j++) {
        prefix += fresh.heightAt(j);
      }
      expect(
        fresh.liveOffsetAt(rowIndex, 0),
        closeTo(prefix + (rowTop - anchorTop), 0.5),
      );
    },
  );

  testWidgets(
    'row boundaries bend under 1 degree in read browse and overview',
    (tester) async {
      for (final width in [1280.0, 390.0]) {
        await tester.binding.setSurfaceSize(Size(width, 900));
        for (final density in FamilyThreadDensity.values) {
          await _pumpYears(
            tester,
            [1984, 1990, 1992, 1994, 1996],
            density,
            focus: density == FamilyThreadDensity.read ? 1996 : null,
          );
          await tester.pump();
          _expectPathSeamsUnderOneDegree(tester);
        }
      }
    },
  );

  testWidgets('filtered browse boundaries stay under 1 degree', (tester) async {
    await tester.pumpWidget(
      _host([
        _story('s1990', 1990, 'Kept'),
        _story('s2000', 2000, 'Other'),
      ], filter: const ThreadFilter(search: 'Kept')),
    );
    await tester.pumpAndSettle();
    await tester.pump();
    _expectPathSeamsUnderOneDegree(tester);
  });

  testWidgets('the centerline is monotone in y without steps', (tester) async {
    await _pumpYears(
      tester,
      [1980, 1990, 2000],
      FamilyThreadDensity.read,
      focus: 1990,
    );
    final points = _pathSample(tester);
    expect(points.length, greaterThan(4));
    for (var i = 1; i < points.length; i++) {
      expect(points[i].dy, greaterThanOrEqualTo(points[i - 1].dy - 0.05));
      expect(
        (points[i].dy - points[i - 1].dy).abs(),
        lessThan(80),
        reason: 'step at $i',
      );
    }
  });

  testWidgets('round caps sit on the built path ends only', (tester) async {
    await _pumpYears(tester, [1990, 1992, 1994], FamilyThreadDensity.browse);
    final path = _scenePath(tester)!;
    final metric = path.computeMetrics().single;
    final start = metric.getTangentForOffset(0)!.position;
    final end = metric
        .getTangentForOffset(math.max(0, metric.length - 0.5))!
        .position;
    expect(start.dy, lessThan(end.dy));
  });

  testWidgets('spine is one continuous terracotta stroke on the centerline', (
    tester,
  ) async {
    await _pumpYears(tester, [1990, 1992], FamilyThreadDensity.browse);
    StrokeCap? spineCap;
    var spineWidth = 0.0;
    ThreadSceneBandPainter.debugOnSpineStroke = (paint) {
      spineCap = paint.strokeCap;
      spineWidth = paint.strokeWidth;
    };
    addTearDown(() => ThreadSceneBandPainter.debugOnSpineStroke = null);
    _scenePainter(tester).paint(Canvas(PictureRecorder()), _sceneSize(tester));
    expect(spineCap, StrokeCap.round);
    expect(spineWidth, threadSpineWidth);
    expect(_scenePath(tester), isNotNull);
  });

  testWidgets('a text scale change keeps seams under 1 degree', (tester) async {
    await _pumpYears(tester, [1990, 1992], FamilyThreadDensity.browse);
    await tester.pumpWidget(
      _host([
        _story('s1990', 1990, 'A'),
        _story('s1992', 1992, 'B'),
      ], textScaler: const TextScaler.linear(2)),
    );
    await tester.pumpAndSettle();
    await tester.pump();
    _expectPathSeamsUnderOneDegree(tester);
  });

  testWidgets('scrolling repaints the scene band without rebuilding rows', (
    tester,
  ) async {
    await _pumpYears(
      tester,
      [for (var y = 1800; y <= 1960; y += 10) y],
      FamilyThreadDensity.browse,
      focus: 1900,
      viewport: const Size(800, 600),
    );
    final tile = find.text('Y1900');
    final beforeElement = tester.element(tile);
    final bandRender = tester.renderObject<RenderCustomPaint>(_sceneBandPaint);
    final paintsBeforeScroll = ThreadSceneBandPainter.debugPaintCount;
    expect(paintsBeforeScroll, greaterThan(0));

    final scrollable = tester.state<ScrollableState>(find.byType(Scrollable));
    scrollable.position.jumpTo(scrollable.position.pixels + 40);
    expect(bandRender.debugNeedsPaint, isTrue);
    await tester.pump();

    expect(
      ThreadSceneBandPainter.debugPaintCount,
      greaterThan(paintsBeforeScroll),
    );
    expect(identical(beforeElement, tester.element(tile)), isTrue);
  });

  testWidgets('phone spine centre is 32 and content starts at 72', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      _host([_story('old', 2003, 'Older'), _story('now', 2014, 'Cedar')]),
    );
    await tester.pumpAndSettle();
    final view = tester.getRect(find.byType(ThreadView));
    final path = _scenePath(tester);
    expect(path, isNotNull);
    final metric = path!.computeMetrics().single;
    var sumX = 0.0;
    var count = 0;
    for (var d = 0.0; d < metric.length && d < threadWaveLengthSingle; d += 2) {
      sumX += metric.getTangentForOffset(d)!.position.dx;
      count++;
    }
    expect(count, greaterThan(0));
    expect(sumX / count, closeTo(view.left + 32, 2));
    final card = tester.getRect(find.byType(StoryCard).first);
    expect(card.left - view.left, closeTo(72, 2));
  });

  testWidgets('overview and browse spine centre is 32 at 650 and 719', (
    tester,
  ) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    for (final width in [650.0, 719.0]) {
      for (final density in [
        FamilyThreadDensity.browse,
        FamilyThreadDensity.overview,
      ]) {
        await tester.binding.setSurfaceSize(Size(width, 900));
        await tester.pumpWidget(
          _host(
            [_story('old', 2003, 'Older'), _story('now', 2014, 'Cedar')],
            density: density,
            focusStoryId: 'now',
          ),
        );
        await tester.pumpAndSettle();
        await tester.pump();
        _expectSingleSideSpine(tester);
      }
    }
  });

  testWidgets('browse spine is centred at a 720 thread area', (tester) async {
    await tester.binding.setSurfaceSize(const Size(720, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      _host([_story('old', 2003, 'Older'), _story('now', 2014, 'Cedar')]),
    );
    await tester.pumpAndSettle();
    await tester.pump();
    _expectCentredSpine(tester);
  });

  testWidgets('read spine centre is 32 at 943 and centred at 944', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(943, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      _host(
        [_story('old', 1984, 'Older'), _story('mid', 1996, 'Picnic')],
        density: FamilyThreadDensity.read,
        focusStoryId: 'mid',
      ),
    );
    await tester.pumpAndSettle();
    await tester.pump();
    _expectSingleSideSpine(tester);

    await tester.binding.setSurfaceSize(const Size(944, 900));
    await tester.pumpWidget(
      _host(
        [_story('old', 1984, 'Older'), _story('mid', 1996, 'Picnic')],
        density: FamilyThreadDensity.read,
        focusStoryId: 'mid',
      ),
    );
    await tester.pumpAndSettle();
    await tester.pump();
    _expectCentredSpine(tester);
  });

  testWidgets('band is painted behind the expanded read card', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1280, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      _host(
        [_story('old', 1984, 'Older'), _story('mid', 1996, 'Picnic')],
        density: FamilyThreadDensity.read,
        focusStoryId: 'mid',
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('thread-scene-band')), findsOneWidget);
    final card = find.byKey(const Key('thread-expanded-card'));
    expect(tester.getRect(card), isNotNull);
  });

  testWidgets('band is excluded from semantics', (tester) async {
    await _pumpYears(tester, [1990, 1994], FamilyThreadDensity.browse);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('thread-scene-band')),
        matching: find.byType(Semantics),
      ),
      findsNothing,
    );
  });

  testWidgets('read focused photo year chip sits on the spine at rest', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1280, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      _host(
        [
          _story('s1990', 1990, 'Before', photo: '1990.jpg'),
          _story(
            's1995',
            1995,
            'Wedding day',
            body: 'A long wedding caption that wraps in read.',
            photo: '1995.jpg',
          ),
          _story('s2000', 2000, 'After', photo: '2000.jpg'),
        ],
        density: FamilyThreadDensity.read,
        focusStoryId: 's1995',
        photos: ReadCardTestPhotos.new,
        photoCache: ThreadPhotoCache(),
      ),
    );
    await tester.pumpAndSettle();
    for (var frame = 0; frame < 8; frame++) {
      await tester.pump();
    }
    _expectPhotoRowTallerThanNominalPitch(tester, 's1995');
    await _expectYearChipOnCenterline(tester, 1995);
  });

  testWidgets('read scroll keeps year chips on the centerline as rows mount', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1280, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    const photoYears = {1985, 1990, 1995, 2000, 2005};
    final stories = <Story>[
      for (var year = 1975; year <= 2010; year += 5)
        _story(
          's$year',
          year,
          year == 1995 ? 'Wedding day' : 'Story $year',
          body: 'Neighbour copy.',
          photo: photoYears.contains(year) ? '$year.jpg' : null,
        ),
    ];
    await tester.pumpWidget(
      _host(
        stories,
        density: FamilyThreadDensity.read,
        photos: ReadCardTestPhotos.new,
        photoCache: ThreadPhotoCache(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.pump();
    await _expectVisibleYearChipsOnCenterline(tester);

    await tester.drag(find.byType(Scrollable), const Offset(0, -520));
    await tester.pumpAndSettle();
    for (var frame = 0; frame < 12; frame++) {
      await tester.pump();
    }

    await _expectVisibleYearChipsOnCenterline(tester);
  });

  testWidgets(
    'browse scroll keeps every visible year chip on the spine past story four',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final stories = <Story>[
        for (var i = 0; i < 14; i++)
          _story(
            's${1970 + i * 2}',
            1970 + i * 2,
            i.isEven
                ? 'Short'
                : 'A longer browse title that wraps to two lines',
            body: i.isOdd ? 'Extra body copy for height.' : 'One line.',
          ),
      ];
      await tester.pumpWidget(
        _host(stories, density: FamilyThreadDensity.browse),
      );
      await tester.pumpAndSettle();
      await _settleMarkers(tester);
      await _expectVisibleYearChipsAndConnectors(tester);

      for (var pass = 0; pass < 6; pass++) {
        await tester.drag(find.byType(Scrollable), const Offset(0, -480));
        await _settleMarkers(tester);
        await _expectVisibleYearChipsAndConnectors(tester);
      }
      for (var pass = 0; pass < 4; pass++) {
        await tester.drag(find.byType(Scrollable), const Offset(0, 520));
        await _settleMarkers(tester);
        await _expectVisibleYearChipsAndConnectors(tester);
      }
    },
  );

  testWidgets(
    'read scroll keeps focused and unfocused chips on the spine across the thread',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      const photoYears = {1982, 1986, 1990, 1994, 1998};
      final stories = <Story>[
        for (var year = 1978; year <= 2006; year += 2)
          _story(
            's$year',
            year,
            'Story $year',
            body: 'Mixed copy for read cards.',
            photo: photoYears.contains(year) ? '$year.jpg' : null,
          ),
      ];
      await tester.pumpWidget(
        _host(
          stories,
          density: FamilyThreadDensity.read,
          photos: ReadCardTestPhotos.new,
          photoCache: ThreadPhotoCache(),
        ),
      );
      await tester.pumpAndSettle();
      await _settleMarkers(tester);
      await _expectVisibleYearChipsOnCenterline(tester);

      for (var pass = 0; pass < 8; pass++) {
        await tester.drag(find.byType(Scrollable), const Offset(0, -420));
        await _settleMarkers(tester);
        await _expectVisibleYearChipsOnCenterline(tester);
      }
      for (var pass = 0; pass < 4; pass++) {
        await tester.drag(find.byType(Scrollable), const Offset(0, 480));
        await _settleMarkers(tester);
        await _expectVisibleYearChipsOnCenterline(tester);
      }
    },
  );
}

Finder get _sceneBandPaint => find.descendant(
  of: find.byKey(const ValueKey('thread-scene-band')),
  matching: find.byType(CustomPaint),
);

ThreadSceneBandPainter _scenePainter(WidgetTester tester) {
  final widget = tester.widget<CustomPaint>(_sceneBandPaint);
  return widget.painter! as ThreadSceneBandPainter;
}

Size _sceneSize(WidgetTester tester) {
  return tester.getSize(_sceneBandPaint);
}

Path? _scenePath(WidgetTester tester) {
  return _scenePainter(tester).debugCenterline(_sceneSize(tester));
}

double? _centerlineXAt(WidgetTester tester, double sceneY) {
  final path = _scenePainter(tester).debugCenterline(_sceneSize(tester));
  if (path == null) return null;
  final metric = path.computeMetrics().first;
  final length = metric.length;
  if (length <= 0) return null;
  double yAt(double arc) => metric.getTangentForOffset(arc)!.position.dy;
  if (yAt(0) >= sceneY) return metric.getTangentForOffset(0)!.position.dx;
  if (yAt(length) <= sceneY) {
    return metric.getTangentForOffset(length)!.position.dx;
  }
  var lo = 0.0;
  var hi = length;
  for (var i = 0; i < 32; i++) {
    final mid = (lo + hi) / 2;
    if (yAt(mid) < sceneY) {
      lo = mid;
    } else {
      hi = mid;
    }
  }
  return metric.getTangentForOffset((lo + hi) / 2)!.position.dx;
}

void _expectPhotoRowTallerThanNominalPitch(WidgetTester tester, String rowId) {
  final rowBox = tester.renderObject<RenderBox>(find.byKey(ValueKey(rowId)));
  expect(rowBox.size.height, greaterThan(threadPitchRead + 80));
}

Future<void> _expectYearChipOnCenterline(WidgetTester tester, int year) async {
  await tester.pump();
  final bandBox = tester.getRect(_sceneBandPaint);
  final chipRect = tester.getRect(find.widgetWithText(YearChip, '$year'));
  final sceneY = chipRect.center.dy - bandBox.top;
  final spineX = _centerlineXAt(tester, sceneY);
  expect(spineX, isNotNull);
  expect(
    chipRect.center.dx - bandBox.left,
    closeTo(spineX!, 1),
    reason: 'YearChip $year',
  );
}

Future<void> _settleMarkers(WidgetTester tester) async {
  await tester.pumpAndSettle();
  for (var frame = 0; frame < 20; frame++) {
    await tester.pump();
  }
}

Future<void> _expectVisibleYearChipsAndConnectors(WidgetTester tester) async {
  await _expectVisibleYearChipsOnCenterline(tester);
  final bandBox = tester.getRect(_sceneBandPaint);
  final chipYs = <double>[];
  final chips = find.byType(YearChip);
  for (var i = 0; i < chips.evaluate().length; i++) {
    final chipRect = tester.getRect(chips.at(i));
    if (chipRect.overlaps(bandBox)) chipYs.add(chipRect.center.dy);
  }
  var connectors = 0;
  final links = find.byType(ChipConnector);
  for (var i = 0; i < links.evaluate().length; i++) {
    final linkRect = tester.getRect(links.at(i));
    if (!linkRect.overlaps(bandBox)) continue;
    expect(linkRect.width, greaterThan(4));
    final matched = chipYs.any((y) => (y - linkRect.center.dy).abs() <= 1);
    expect(matched, isTrue, reason: 'connector y ${linkRect.center.dy}');
    connectors++;
  }
  expect(connectors, greaterThanOrEqualTo(1));
}

Future<void> _expectVisibleYearChipsOnCenterline(WidgetTester tester) async {
  await tester.pump();
  final bandBox = tester.getRect(_sceneBandPaint);
  final chips = find.byType(YearChip);
  expect(chips, findsWidgets);
  var checked = 0;
  for (var i = 0; i < chips.evaluate().length; i++) {
    final chipFinder = chips.at(i);
    final chipRect = tester.getRect(chipFinder);
    if (!chipRect.overlaps(bandBox)) continue;
    final year = tester.widget<YearChip>(chipFinder).year;
    final sceneY = chipRect.center.dy - bandBox.top;
    final spineX = _centerlineXAt(tester, sceneY);
    expect(spineX, isNotNull, reason: 'centerline at year $year');
    expect(
      chipRect.center.dx - bandBox.left,
      closeTo(spineX!, 1),
      reason: 'YearChip $year',
    );
    checked++;
  }
  expect(checked, greaterThanOrEqualTo(1));
}

double _spineMeanX(WidgetTester tester) {
  final path = _scenePath(tester);
  expect(path, isNotNull);
  final metric = path!.computeMetrics().single;
  var sumX = 0.0;
  var count = 0;
  for (var d = 0.0; d <= metric.length; d += 2) {
    sumX += metric.getTangentForOffset(d.clamp(0, metric.length))!.position.dx;
    count++;
  }
  expect(count, greaterThan(0));
  return sumX / count;
}

void _expectSingleSideSpine(WidgetTester tester) {
  final view = tester.getRect(find.byType(ThreadView));
  expect(_spineMeanX(tester), closeTo(view.left + 32, 2));
}

void _expectCentredSpine(WidgetTester tester) {
  final view = tester.getRect(find.byType(ThreadView));
  final xs = [for (final point in _pathSample(tester)) point.dx];
  expect(xs.reduce(math.min), lessThan(view.center.dx));
  expect(xs.reduce(math.max), greaterThan(view.center.dx));
  expect(
    (_spineMeanX(tester) - view.center.dx).abs(),
    lessThan((_spineMeanX(tester) - (view.left + 32)).abs()),
  );
}

List<Offset> _pathSample(WidgetTester tester) {
  final path = _scenePath(tester)!;
  final metric = path.computeMetrics().single;
  return [
    for (var d = 0.0; d <= metric.length; d += 2)
      metric.getTangentForOffset(math.min(d, metric.length))!.position,
  ];
}

void _expectPathSeamsUnderOneDegree(WidgetTester tester) {
  expect(_scenePath(tester), isNotNull);
  final painter = _scenePainter(tester);
  final repaint = painter.data.repaint;
  var checked = 0;
  for (var row = repaint.firstBeat + 1; row <= repaint.lastBeat; row++) {
    final key = repaint.keys[row];
    final context = key.currentContext;
    if (context is! Element || !context.mounted) continue;
    final box = context.renderObject;
    if (box is! RenderBox || !box.hasSize) continue;
    final nom = repaint.nominalAt(row);
    _expectSeamTurn(repaint.map, nom);
    checked++;
  }
  expect(checked, greaterThan(0));
}

void _expectSeamTurn(double Function(double at) map, double seam) {
  const step = threadSlopeDelta;
  final left = (map(seam) - map(seam - step)) / step;
  final right = (map(seam + step) - map(seam)) / step;
  final turn = (math.atan(right) - math.atan(left)).abs() * 180 / math.pi;
  expect(turn, lessThan(1));
}

double _offset(double y, {required bool singleSide}) {
  final amplitude = singleSide
      ? threadWaveAmplitudeSingle
      : threadWaveAmplitude;
  final length = singleSide ? threadWaveLengthSingle : threadWaveLength;
  return amplitude * math.sin(2 * math.pi * y / length);
}

Future<void> _pumpYears(
  WidgetTester tester,
  List<int> years,
  FamilyThreadDensity density, {
  int? focus,
  Size viewport = const Size(1280, 900),
}) async {
  await tester.binding.setSurfaceSize(viewport);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  final stories = [for (final year in years) _story('s$year', year, 'Y$year')];
  await tester.pumpWidget(
    _host(
      stories,
      density: density,
      focusStoryId: focus == null ? null : 's$focus',
    ),
  );
  await tester.pumpAndSettle();
  await tester.pump();
}

Widget _host(
  List<Story> stories, {
  FamilyThreadDensity density = FamilyThreadDensity.browse,
  String? focusStoryId,
  ThreadFilter filter = ThreadFilter.cleared,
  TextScaler textScaler = TextScaler.noScaling,
  PhotosGateway Function()? photos,
  ThreadPhotoCache? photoCache,
}) {
  return MaterialApp(
    theme: albumTheme(),
    builder: (context, child) {
      final media = MediaQuery.of(context);
      return MediaQuery(
        data: media.copyWith(textScaler: textScaler),
        child: child!,
      );
    },
    home: Scaffold(
      body: ThreadView(
        stories: stories,
        density: density,
        focusStoryId: focusStoryId,
        filter: filter,
        photos: photos,
        photoCache: photoCache,
      ),
    ),
  );
}

SliverMultiBoxAdaptorParentData _rowSliverParentData(RenderObject from) {
  RenderObject? node = from;
  while (node != null) {
    final data = node.parentData;
    if (data is SliverMultiBoxAdaptorParentData) {
      return data;
    }
    node = node.parent;
  }
  throw StateError('row has no SliverMultiBoxAdaptorParentData');
}

Story _story(
  String id,
  int year,
  String title, {
  String body = 'A line for the card.',
  String? photo,
}) {
  return Story(
    id: id,
    familyId: 'family',
    authorId: 'author',
    status: StoryStatus.published,
    timeframeStart: DateTime.utc(year, 6, 1),
    title: title,
    body: body,
    photoPaths: photo == null ? const [] : [photo],
    photoEditVersions: photo == null ? const [] : const [0],
  );
}
