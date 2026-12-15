import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:tell_me_a_story/core/theme/album_theme.dart';
import 'package:tell_me_a_story/data/family_thread_density.dart';
import 'package:tell_me_a_story/data/stories_api.dart';
import 'package:tell_me_a_story/features/family_thread/story_card.dart';
import 'package:tell_me_a_story/features/family_thread/thread_band.dart';
import 'package:tell_me_a_story/features/family_thread/thread_beat_tile.dart';
import 'package:tell_me_a_story/features/family_thread/thread_filter.dart';
import 'package:tell_me_a_story/features/family_thread/thread_view.dart';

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
    expect(threadWaveOffset(180, singleSide: false), closeTo(0, 1e-9));
    expect(threadWaveOffset(360, singleSide: false), closeTo(0, 1e-9));
    expect(
      threadWaveOffset(42.5, singleSide: false),
      threadWaveOffset(42.5, singleSide: false),
    );
    expect(
      threadWaveOffset(70, singleSide: true),
      closeTo(_offset(70, singleSide: true), 1e-9),
    );
    expect(threadWaveOffset(140, singleSide: true), closeTo(0, 1e-9));
    expect(threadWaveOffset(280, singleSide: true), closeTo(0, 1e-9));
  });

  testWidgets('offset is zero at the first beat', (tester) async {
    await tester.pumpWidget(_host([_story('a', 1980, 'Ada')]));
    await tester.pumpAndSettle();

    final band = _band(const ValueKey('y1980'));
    final size = tester.getSize(band);
    final painter = _painter(tester, band);
    expect(painter.band.axisTop + painter.band.axisBottom, closeTo(0, 1e-9));
    expect(_nearestBase(painter, size), lessThan(0.5));
    expect(threadWaveOffset(0, singleSide: false), 0);
    expect(threadWaveOffset(0, singleSide: true), 0);

    await _pumpYears(tester, [1990, 1994], FamilyThreadDensity.browse);
    final older = _painter(tester, _band(const ValueKey('y1990')));
    final newer = _painter(tester, _band(const ValueKey('y1994')));
    expect(older.band.axisTop + older.band.axisBottom, closeTo(0, 1e-6));
    expect((newer.band.axisTop + newer.band.axisBottom).abs(), greaterThan(1));
  });

  testWidgets('rows advance the axis by their nominal pitch', (tester) async {
    await _pumpYears(tester, [1972, 1996], FamilyThreadDensity.overview);
    _expectSpan(tester, const ValueKey('d1970'), 104);
    _expectSpan(tester, const ValueKey('d1990'), 104);
    _expectContinuous(tester, const ValueKey('d1970'), const ValueKey('d1990'));

    await _pumpYears(tester, [1990, 1992], FamilyThreadDensity.browse);
    _expectSpan(tester, const ValueKey('landmark-1990'), 56);
    _expectSpan(tester, const ValueKey('y1990'), 96);
    _expectSpan(tester, const ValueKey('y1992'), 96);
    _expectContinuous(
      tester,
      const ValueKey('landmark-1990'),
      const ValueKey('y1990'),
    );

    await _pumpYears(tester, [1984], FamilyThreadDensity.read);
    _expectSpan(tester, const ValueKey('s1984'), 320);

    await tester.pumpWidget(
      _host([
        _story('s1990', 1990, 'Kept'),
        _story('s2000', 2000, 'Other'),
      ], filter: const ThreadFilter(search: 'Kept')),
    );
    await tester.pumpAndSettle();
    _expectSpan(tester, const ValueKey('y1990'), 96);
    _expectSpan(tester, const ValueKey('y2000'), 44);
  });

  testWidgets('band slices meet at row edges', (tester) async {
    await _pumpYears(tester, [1990, 1992, 1994], FamilyThreadDensity.browse);
    _expectSeam(tester, const ValueKey('y1990'), const ValueKey('y1992'));
    _expectSeam(tester, const ValueKey('y1992'), const ValueKey('y1994'));
  });

  testWidgets(
    'alternating band is 28 wide with amplitude 24 and wavelength 360',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(800, 600));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(_host([_story('a', 1980, 'Ada')]));
      await tester.pumpAndSettle();

      final band = _band(const ValueKey('y1980'));
      final painter = _painter(tester, band);
      final view = tester.getRect(find.byType(ThreadView));
      expect(painter.strokeWidth, 28);
      expect(painter.bandPaint.strokeWidth, 28);
      expect(threadWaveOffset(90, singleSide: false), closeTo(24, 1e-9));
      expect(threadWaveOffset(360, singleSide: false), closeTo(0, 1e-9));
      expect(tester.getRect(band).center.dx, closeTo(view.center.dx, 1));
      expect(painter.band.singleSide, isFalse);
    },
  );

  testWidgets('alternating band stays inside its 76 lane', (tester) async {
    await _pumpYears(tester, [1990, 1994], FamilyThreadDensity.browse);
    for (final key in [const ValueKey('y1990'), const ValueKey('y1994')]) {
      final band = _band(key);
      final size = tester.getSize(band);
      expect(size.width, 76);
      _expectStrokeInside(tester, band, lane: 76, stroke: 28);
    }
  });

  testWidgets(
    'single-side band is 16 wide with amplitude 6 and wavelength 280 at 32 from the left',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(_host([_story('a', 1980, 'Ada')]));
      await tester.pumpAndSettle();

      final band = _band(const ValueKey('y1980'));
      final painter = _painter(tester, band);
      final rect = tester.getRect(band);
      final view = tester.getRect(find.byType(ThreadView));
      expect(painter.strokeWidth, 16);
      expect(painter.band.singleSide, isTrue);
      expect(
        threadWaveOffset(70, singleSide: true),
        closeTo(_offset(70, singleSide: true), 1e-9),
      );
      expect(threadWaveOffset(280, singleSide: true), closeTo(0, 1e-9));
      expect(rect.center.dx - view.left, closeTo(32, 0.5));
    },
  );

  testWidgets('single-side band stays inside its 28 lane', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(_host([_story('a', 1980, 'Ada')]));
    await tester.pumpAndSettle();

    final band = _band(const ValueKey('y1980'));
    expect(tester.getSize(band).width, 28);
    _expectStrokeInside(tester, band, lane: 28, stroke: 16);
  });

  testWidgets('band has round ends only on the first and last beats', (
    tester,
  ) async {
    await _pumpYears(tester, [1990, 1992, 1994], FamilyThreadDensity.browse);
    _expectCaps(tester, const ValueKey('landmark-1990'), start: 0, end: 0);
    _expectCaps(tester, const ValueKey('y1990'), start: 1, end: 0);
    _expectCaps(tester, const ValueKey('y1992'), start: 0, end: 0);
    _expectCaps(tester, const ValueKey('y1994'), start: 0, end: 1);

    final first = _band(const ValueKey('y1990'));
    final size = tester.getSize(first);
    final painter = _painter(tester, first);
    final cap = painter.capCenters(size).single;
    expect(cap.dy, closeTo(-(painter.strokeWidth / 2), 0.5));
  });

  testWidgets('spine dashes are 2 wide with a period near 10 along the path', (
    tester,
  ) async {
    await _pumpYears(tester, [1990, 1992], FamilyThreadDensity.browse);
    _expectDash(tester, const ValueKey('landmark-1990'), nearTen: false);
    await _pumpYears(
      tester,
      [1984, 1996],
      FamilyThreadDensity.read,
      focus: 1984,
    );
    _expectDash(tester, const ValueKey('s1996'), nearTen: true);
  });

  testWidgets('a size change keeps every seam under 1 degree in one frame', (
    tester,
  ) async {
    await _pumpYears(tester, [1990, 1992, 1994], FamilyThreadDensity.browse);
    await tester.pumpWidget(
      _host([
        _story('s1990', 1990, 'Y1990'),
        _story('s1992', 1992, 'Y1992'),
        _story('s1994', 1994, 'Y1994'),
      ], textScaler: const TextScaler.linear(2)),
    );
    _expectBend(tester, const ValueKey('y1990'), const ValueKey('y1992'));
    _expectBend(tester, const ValueKey('y1992'), const ValueKey('y1994'));
    _expectBend(
      tester,
      const ValueKey('landmark-1990'),
      const ValueKey('y1990'),
    );
  });

  testWidgets('the clipped seam keeps the full stroke width', (tester) async {
    await _pumpYears(tester, [1990, 1992], FamilyThreadDensity.browse);
    final band = _band(const ValueKey('y1992'));
    final size = tester.getSize(band);
    final painter = _painter(tester, band);
    final span = await _paintedSpan(tester, painter, size);
    expect(span, greaterThan(painter.strokeWidth - 4));
  });

  testWidgets('the first dash on the oldest beat starts at the knot', (
    tester,
  ) async {
    await _pumpYears(tester, [1990, 1994], FamilyThreadDensity.browse);
    final band = _band(const ValueKey('y1990'));
    final size = tester.getSize(band);
    final painter = _painter(tester, band);
    final knot = painter.knotCenter(size)!;
    final start = painter
        .dashedSpine(size)
        .computeMetrics()
        .first
        .getTangentForOffset(0)!
        .position;
    expect(start.dy, closeTo(knot.dy, 1.5));
    expect(start.dx, closeTo(knot.dx, 1.5));
  });

  testWidgets('the knot dash is a full 5 along the spine', (tester) async {
    await _pumpYears(tester, [1990, 1994], FamilyThreadDensity.browse);
    final band = _band(const ValueKey('y1990'));
    final size = tester.getSize(band);
    final painter = _painter(tester, band);
    final dash = painter.dashedSpine(size).computeMetrics().first;
    expect(dash.length, closeTo(threadDashHalf, 0.6));
  });

  testWidgets('filtered read map seam stays under 1 degree on 12px rows', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        [
          _story('kept', 1990, 'Kept'),
          _story('skipped', 1996, 'Skipped'),
          _story('newest', 2004, 'Newest'),
        ],
        density: FamilyThreadDensity.read,
        filter: const ThreadFilter(search: 'Kept'),
        focusStoryId: 'kept',
      ),
    );
    await tester.pumpAndSettle();
    await tester.pump();
    final skipped = _painter(tester, _band(const ValueKey('skipped')));
    final seam = skipped.band.heights.nominalStart(skipped.band.row);
    _expectSeamTurn(skipped.band.heights.map, seam);
    final span = await _paintedSpan(
      tester,
      skipped,
      tester.getSize(_band(const ValueKey('skipped'))),
    );
    expect(span, closeTo(skipped.strokeWidth, 5));
  });

  testWidgets('clearing the filter picks up the taller matching row height', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host([
        _story('s1990', 1990, 'Kept'),
        _story('s2000', 2000, 'Other'),
      ], filter: const ThreadFilter(search: 'Kept')),
    );
    await tester.pumpAndSettle();
    await tester.pump();
    _expectSpan(tester, const ValueKey('y2000'), 44);

    await tester.pumpWidget(
      _host([_story('s1990', 1990, 'Kept'), _story('s2000', 2000, 'Other')]),
    );
    await tester.pumpAndSettle();
    await tester.pump();
    _expectSpan(tester, const ValueKey('y2000'), 96);
    final below = _painter(tester, _band(const ValueKey('y2000')));
    _expectSeamTurn(
      below.band.heights.map,
      below.band.heights.nominalStart(below.band.row),
    );
  });

  testWidgets('a seam dash gap matches one dash gap', (tester) async {
    await _pumpYears(tester, [1990, 1992, 1994], FamilyThreadDensity.browse);
    _expectDashSeam(tester, const ValueKey('y1990'), const ValueKey('y1992'));
    _expectDashSeam(tester, const ValueKey('y1992'), const ValueKey('y1994'));
  });

  testWidgets('knot sits on the spine 8 below the top of the first beat', (
    tester,
  ) async {
    await _pumpYears(tester, [1990, 1994], FamilyThreadDensity.browse);
    final band = _band(const ValueKey('y1990'));
    final size = tester.getSize(band);
    final painter = _painter(tester, band);
    final knot = painter.knotCenter(size)!;
    expect(threadKnotDiameter, 8);
    expect(knot.dy, closeTo(8, 0.01));
    expect(knot.dx, closeTo(painter.xAt(8, size.height), 0.01));
    expect(
      _painter(tester, _band(const ValueKey('y1994'))).knotCenter(size),
      isNull,
    );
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
    final band = tester.getRect(_band(const ValueKey('y2003')));
    expect(band.center.dx - view.left, closeTo(32, 0.5));
    final card = tester.getRect(find.byType(StoryCard).first);
    expect(card.left - view.left, closeTo(72, 1));
  });

  testWidgets('band path is not rebuilt while scrolling', (tester) async {
    final years = [for (var year = 1800; year <= 1960; year += 10) year];
    await _pumpYears(
      tester,
      years,
      FamilyThreadDensity.browse,
      focus: 1900,
      viewport: const Size(800, 600),
    );
    final band = _band(const ValueKey('y1900'));
    final before = _painter(tester, band);
    final bandTop = tester.getRect(band).top;
    final tileTop = tester.getRect(_tile('Y1900')).top;

    final scrollable = tester.state<ScrollableState>(find.byType(Scrollable));
    scrollable.position.jumpTo(scrollable.position.pixels + 48);
    await tester.pump();

    final afterBand = _band(const ValueKey('y1900'));
    final after = _painter(tester, afterBand);
    expect(after.shouldRepaint(before), isFalse);
    expect(after.band.axisTop, before.band.axisTop);
    expect(after.band.axisBottom, before.band.axisBottom);
    final movedBand = tester.getRect(afterBand).top - bandTop;
    final movedTile = tester.getRect(_tile('Y1900')).top - tileTop;
    expect(movedBand, closeTo(movedTile, 0.5));
    expect(movedBand, isNot(closeTo(0, 0.5)));
  });

  testWidgets(
    'inserting a newer row off screen does not change the band on screen',
    (tester) async {
      final years = [for (var year = 1800; year <= 1960; year += 10) year];
      await _pumpYears(
        tester,
        years,
        FamilyThreadDensity.browse,
        focus: 1900,
        viewport: const Size(800, 500),
      );
      final band = _band(const ValueKey('y1900'));
      final before = _painter(tester, band);
      final size = tester.getSize(band);
      final x = before.xAt(size.height / 2, size.height);

      final stories = [
        for (final year in years) _story('s$year', year, 'Y$year'),
        _story('s2020', 2020, 'Y2020'),
      ];
      await tester.pumpWidget(
        _host(
          stories,
          density: FamilyThreadDensity.browse,
          focusStoryId: 's1900',
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('y2020')), findsNothing);
      final afterBand = _band(const ValueKey('y1900'));
      final after = _painter(tester, afterBand);
      final afterSize = tester.getSize(afterBand);
      expect(after.band.axisTop, closeTo(before.band.axisTop, 1e-9));
      expect(after.band.axisBottom, closeTo(before.band.axisBottom, 1e-9));
      expect(
        after.xAt(afterSize.height / 2, afterSize.height),
        closeTo(x, 0.01),
      );
    },
  );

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

    final band = _band(const ValueKey('mid'));
    final card = find.byKey(const Key('thread-expanded-card'));
    expect(tester.getRect(card).overlaps(tester.getRect(band)), isTrue);
    final stack = tester.widget<Stack>(
      find.ancestor(of: band, matching: find.byType(Stack)).first,
    );
    expect(stack.children.first, isA<Positioned>());
    final positioned = stack.children.first as Positioned;
    expect(positioned.child, isA<ThreadBand>());
    expect(
      find.descendant(of: find.byWidget(stack.children.last), matching: card),
      findsOneWidget,
    );
  });

  testWidgets('band is excluded from semantics', (tester) async {
    final handle = tester.ensureSemantics();
    try {
      await tester.pumpWidget(_host([_story('a', 1980, 'Ada')]));
      await tester.pumpAndSettle();

      final render = tester.renderObject(_band(const ValueKey('y1980')));
      expect(render.debugSemantics, isNull);
      expect(
        find.bySemanticsLabel(RegExp('band|spine', caseSensitive: false)),
        findsNothing,
      );
    } finally {
      handle.dispose();
    }
  });

  testWidgets('slices still meet after rows grow at text scale 2', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(800, 2400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      _host(
        [
          _story('s1990', 1990, 'Y1990'),
          _story('s1992', 1992, 'Y1992'),
          _story('s1994', 1994, 'Y1994'),
        ],
        textScaler: const TextScaler.linear(2),
        focusStoryId: 's1992',
      ),
    );
    await tester.pumpAndSettle();

    _expectSeam(tester, const ValueKey('y1990'), const ValueKey('y1992'));
    final band = _band(const ValueKey('y1994'));
    final size = tester.getSize(band);
    final painter = _painter(tester, band);
    expect(painter.band.axisBottom - painter.band.axisTop, closeTo(96, 1e-9));
    expect(size.height, isNot(closeTo(96, 0.5)));
    final nominal = (painter.band.axisTop + painter.band.axisBottom) / 2;
    expect(
      threadWaveOffset(nominal, singleSide: false),
      closeTo(_offset(nominal), 1e-9),
    );
    expect(_nearestBase(painter, size), lessThan(1));
  });
}

double _nearestBase(ThreadBandPainter painter, Size size) {
  var nearest = double.infinity;
  for (var y = 0.0; y <= size.height; y += 0.5) {
    final gap = (painter.xAt(y, size.height) - size.width / 2).abs();
    if (gap < nearest) nearest = gap;
  }
  return nearest;
}

void _expectBend(
  WidgetTester tester,
  ValueKey<String> upper,
  ValueKey<String> lower,
) {
  final aboveBand = _band(upper);
  final belowBand = _band(lower);
  final above = _painter(
    tester,
    aboveBand,
  ).centerline(tester.getSize(aboveBand));
  final below = _painter(
    tester,
    belowBand,
  ).centerline(tester.getSize(belowBand));
  final aboveMetric = above.computeMetrics().single;
  final belowMetric = below.computeMetrics().single;
  final end = aboveMetric.getTangentForOffset(
    math.max(0, aboveMetric.length - 1),
  )!;
  final start = belowMetric.getTangentForOffset(
    math.min(1, belowMetric.length),
  )!;
  var turn = (end.angle - start.angle).abs() * 180 / math.pi;
  if (turn > 180) {
    turn = 360 - turn;
  }
  expect(turn, lessThan(1), reason: '$upper to $lower');
}

Future<int> _paintedSpan(
  WidgetTester tester,
  ThreadBandPainter painter,
  Size size,
) async {
  final span = await tester.runAsync(() async {
    final recorder = PictureRecorder();
    final canvas = Canvas(recorder);
    painter.paint(canvas, size);
    final picture = recorder.endRecording();
    final width = math.max(1, size.width.ceil());
    final height = math.max(1, size.height.ceil());
    final image = await picture.toImage(width, height);
    final bytes = await image.toByteData();
    image.dispose();
    picture.dispose();
    if (bytes == null) {
      return 0;
    }
    final y = height > 2 ? 1 : 0;
    var minX = width;
    var maxX = -1;
    for (var x = 0; x < width; x++) {
      final alpha = bytes.getUint8((y * width + x) * 4 + 3);
      if (alpha < 128) {
        continue;
      }
      if (x < minX) {
        minX = x;
      }
      if (x > maxX) {
        maxX = x;
      }
    }
    if (maxX < minX) {
      return 0;
    }
    return maxX - minX + 1;
  });
  return span ?? 0;
}

void _expectDashSeam(
  WidgetTester tester,
  ValueKey<String> upper,
  ValueKey<String> lower,
) {
  final aboveBand = _band(upper);
  final belowBand = _band(lower);
  final aboveSize = tester.getSize(aboveBand);
  final belowSize = tester.getSize(belowBand);
  final above = _painter(tester, aboveBand);
  final below = _painter(tester, belowBand);
  final aboveLine = above.centerline(aboveSize);
  final belowLine = below.centerline(belowSize);
  final aboveArc = aboveLine.computeMetrics().single.length;
  final belowArc = belowLine.computeMetrics().single.length;
  final tail =
      aboveArc -
      threadPathArcNearest(
        aboveLine.computeMetrics().single,
        _pathEnd(above.dashedSpine(aboveSize)),
      );
  final head = threadPathArcNearest(
    belowLine.computeMetrics().single,
    _pathStart(below.dashedSpine(belowSize)),
  );
  final period = aboveArc / math.max(1, (aboveArc / threadDashUnit).round());
  expect(tail + head, closeTo(period / 2, 1.5), reason: '$upper to $lower');
  expect(belowArc, greaterThan(0));
}

Offset _pathStart(Path path) {
  return path.computeMetrics().first.getTangentForOffset(0)!.position;
}

Offset _pathEnd(Path path) {
  final last = path.computeMetrics().last;
  final end = math.max(0.0, last.length - 0.01);
  return last.getTangentForOffset(end)!.position;
}

void _expectSeamTurn(double Function(double at) map, double seam) {
  const step = threadSlopeDelta;
  final left = (map(seam) - map(seam - step)) / step;
  final right = (map(seam + step) - map(seam)) / step;
  final turn = (math.atan(right) - math.atan(left)).abs() * 180 / math.pi;
  expect(turn, lessThan(1));
}

void _expectDash(
  WidgetTester tester,
  ValueKey<String> key, {
  required bool nearTen,
}) {
  final band = _band(key);
  final size = tester.getSize(band);
  final painter = _painter(tester, band);
  final line = painter.centerline(size);
  final arc = line.computeMetrics().single.length;
  final count = math.max(1, (arc / 10).round());
  final period = arc / count;
  final dashes = painter.dashedSpine(size).computeMetrics().toList();
  expect(painter.spinePaint.strokeWidth, 2);
  expect(painter.spinePaint.strokeCap, StrokeCap.butt);
  expect(painter.spinePaint.color.toARGB32(), albumTerracotta.toARGB32());
  expect(dashes, hasLength(count));
  final fraction = nearTen ? 0.03 : 0.125;
  expect(dashes.first.length, closeTo(period / 2, period * fraction));
  if (nearTen) expect(period, closeTo(10, 0.3));
  final lineStart = line.computeMetrics().single.getTangentForOffset(0)!;
  final dashStart = dashes.first.getTangentForOffset(0)!;
  expect(dashStart.position.dx, closeTo(lineStart.position.dx, 0.01));
  expect(dashStart.position.dy, closeTo(lineStart.position.dy, 0.01));
}

double _offset(double y, {bool singleSide = false}) {
  final amplitude = singleSide ? 6.0 : 24.0;
  final length = singleSide ? 280.0 : 360.0;
  return amplitude * math.sin(2 * math.pi * y / length);
}

Future<void> _pumpYears(
  WidgetTester tester,
  List<int> years,
  FamilyThreadDensity density, {
  int? focus,
  Size viewport = const Size(800, 2400),
}) async {
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.binding.setSurfaceSize(viewport);
  final id = focus == null ? null : 's$focus';
  await tester.pumpWidget(
    _host(
      [for (final year in years) _story('s$year', year, 'Y$year')],
      density: density,
      focusStoryId: id,
    ),
  );
  await tester.pumpAndSettle();
}

void _expectSpan(WidgetTester tester, ValueKey<String> key, double pitch) {
  final painter = _painter(tester, _band(key));
  expect(
    painter.band.axisBottom - painter.band.axisTop,
    closeTo(pitch, 1e-9),
    reason: '$key',
  );
}

void _expectContinuous(
  WidgetTester tester,
  ValueKey<String> upper,
  ValueKey<String> lower,
) {
  final above = _painter(tester, _band(upper));
  final below = _painter(tester, _band(lower));
  expect(below.band.axisTop, closeTo(above.band.axisBottom, 1e-9));
}

void _expectSeam(
  WidgetTester tester,
  ValueKey<String> upper,
  ValueKey<String> lower,
) {
  final aboveBand = _band(upper);
  final belowBand = _band(lower);
  final aboveSize = tester.getSize(aboveBand);
  final belowSize = tester.getSize(belowBand);
  final abovePath = _painter(tester, aboveBand).centerline(aboveSize);
  final belowPath = _painter(tester, belowBand).centerline(belowSize);
  final aboveEdge = _atY(abovePath, aboveSize.height);
  final belowEdge = _atY(belowPath, 0);
  final aboveRect = tester.getRect(aboveBand);
  final belowRect = tester.getRect(belowBand);
  expect(
    aboveRect.left + aboveEdge.dx,
    closeTo(belowRect.left + belowEdge.dx, 0.05),
    reason: '$upper to $lower',
  );
}

void _expectCaps(
  WidgetTester tester,
  ValueKey<String> key, {
  required int start,
  required int end,
}) {
  final band = _band(key);
  final painter = _painter(tester, band);
  final caps = painter.capCenters(tester.getSize(band));
  final startCaps = caps.where((cap) => painter.band.roundStart);
  final endCaps = caps.where((cap) => painter.band.roundEnd);
  expect(startCaps.length, start, reason: '$key start');
  expect(endCaps.length, end, reason: '$key end');
}

void _expectStrokeInside(
  WidgetTester tester,
  Finder band, {
  required double lane,
  required double stroke,
}) {
  final size = tester.getSize(band);
  final path = _painter(tester, band).centerline(size);
  final metric = path.computeMetrics().single;
  final half = stroke / 2;
  for (var distance = 0.0; distance <= metric.length; distance += 4) {
    final point = metric
        .getTangentForOffset(math.min(distance, metric.length))!
        .position;
    expect(point.dx - half, greaterThanOrEqualTo(-0.05));
    expect(point.dx + half, lessThanOrEqualTo(lane + 0.05));
  }
}

Offset _atY(Path path, double y) {
  final metric = path.computeMetrics().single;
  Offset? best;
  var bestDy = double.infinity;
  for (var distance = 0.0; distance <= metric.length; distance += 0.5) {
    final tangent = metric.getTangentForOffset(
      math.min(distance, math.max(0, metric.length - 0.001)),
    );
    if (tangent == null) continue;
    final dy = (tangent.position.dy - y).abs();
    if (dy < bestDy) {
      bestDy = dy;
      best = tangent.position;
    }
  }
  expect(bestDy, lessThan(0.6));
  return best!;
}

ThreadBandPainter _painter(WidgetTester tester, Finder band) {
  final paint = tester.widget<CustomPaint>(
    find.descendant(of: band, matching: find.byType(CustomPaint)),
  );
  return paint.painter! as ThreadBandPainter;
}

Finder _band(ValueKey<String> key) {
  return find.descendant(
    of: find.byKey(key),
    matching: find.byType(ThreadBand),
  );
}

Finder _tile(String title) => find.widgetWithText(ThreadBeatTile, title);

Widget _host(
  List<Story> stories, {
  FamilyThreadDensity density = FamilyThreadDensity.browse,
  String? focusStoryId,
  ThreadFilter filter = ThreadFilter.cleared,
  TextScaler textScaler = TextScaler.noScaling,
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
      ),
    ),
  );
}

Story _story(String id, int year, String title) {
  return Story(
    id: id,
    familyId: 'family',
    authorId: 'author',
    status: StoryStatus.published,
    timeframeStart: DateTime.utc(year, 6, 1),
    title: title,
    body: 'A line for the card.',
  );
}
