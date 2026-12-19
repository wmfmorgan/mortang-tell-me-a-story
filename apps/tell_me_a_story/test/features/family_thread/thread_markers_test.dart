import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:tell_me_a_story/core/theme/album_theme.dart';
import 'package:tell_me_a_story/data/family_thread_density.dart';
import 'package:tell_me_a_story/data/stories_api.dart';
import 'package:tell_me_a_story/features/family_thread/beat_node.dart';
import 'package:tell_me_a_story/features/family_thread/hollow_dot.dart';
import 'package:tell_me_a_story/features/family_thread/story_card.dart';
import 'package:tell_me_a_story/features/family_thread/thread_band.dart';
import 'package:tell_me_a_story/features/family_thread/thread_filter.dart';
import 'package:tell_me_a_story/features/family_thread/thread_view.dart';
import 'package:tell_me_a_story/features/family_thread/year_chip.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  test('spine x at the oldest beat centre is the base line', () {
    final repaint = ThreadBandRepaint()
      ..prepare(
        pitches: const [96, 96],
        rowIds: const ['a', 'b'],
        keys: [GlobalKey(), GlobalKey()],
        firstBeat: 0,
        lastBeat: 1,
        oldestBeat: 0,
      );
    expect(
      threadSpineXAt(
        repaint: repaint,
        rowIndex: 0,
        liveYInRow: 48,
        spineCenterX: 640,
        singleSide: false,
      ),
      closeTo(640, 0.01),
    );
  });

  testWidgets('browse year chip sits on the spine at the row centre', (
    tester,
  ) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.binding.setSurfaceSize(const Size(1280, 900));
    await tester.pumpWidget(
      _host([
        _story('old', 1984, 'Older'),
        _story('new', 1996, 'Newest'),
      ], focusStoryId: 'old'),
    );
    await tester.pumpAndSettle();

    final view = tester.getRect(find.byType(ThreadView));
    final chip = tester.getRect(find.widgetWithText(YearChip, '1984'));
    final row = tester.getRect(find.byKey(const ValueKey('y1984')));
    expect(chip.center.dx, closeTo(view.center.dx, 1));
    expect(chip.center.dy, closeTo(row.center.dy, 1));
    expect(find.byType(YearChip), findsNWidgets(2));
    expect(find.byType(BeatNode), findsNothing);
  });

  testWidgets('overview matching decades show nodes and no chips', (
    tester,
  ) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.binding.setSurfaceSize(const Size(1280, 900));
    await tester.pumpWidget(
      _host(
        [_story('old', 1984, 'Older'), _story('new', 1996, 'Newest')],
        density: FamilyThreadDensity.overview,
        focusStoryId: 'old',
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(BeatNode), findsNWidgets(2));
    expect(find.byType(YearChip), findsNothing);
    final view = tester.getRect(find.byType(ThreadView));
    final node = tester.getRect(find.byType(BeatNode).first);
    expect(node.center.dx, closeTo(view.center.dx, 24));
  });

  testWidgets('read alternating focused chip clears the card top by 16', (
    tester,
  ) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.binding.setSurfaceSize(const Size(944, 900));
    await tester.pumpWidget(
      _host(
        [_story('old', 1984, 'Older'), _story('new', 1996, 'Newest')],
        density: FamilyThreadDensity.read,
        focusStoryId: 'new',
      ),
    );
    await tester.pumpAndSettle();
    await tester.pump();

    final card = tester.getRect(find.byType(StoryCard));
    final chip = tester.getRect(find.widgetWithText(YearChip, '1996'));
    final row = tester.getRect(find.byKey(const ValueKey('new')));
    expect(card.top - chip.bottom, closeTo(16, 1));
    expect(chip.top, greaterThanOrEqualTo(row.top - 0.5));
    expect(
      tester.widget<YearChip>(find.widgetWithText(YearChip, '1996')).focused,
      isTrue,
    );
  });

  testWidgets('chip horizontal position matches the painted spine', (
    tester,
  ) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.binding.setSurfaceSize(const Size(1280, 900));
    await tester.pumpWidget(
      _host([
        _story('old', 1984, 'Older'),
        _story('new', 1996, 'Newest'),
      ], focusStoryId: 'old'),
    );
    await tester.pumpAndSettle();
    await tester.pump();
    await _expectChipOnSpine(tester, '1984');

    await tester.pumpWidget(
      _host([
        _story('old', 1984, 'Older'),
        _story('new', 1996, 'Newest'),
      ], focusStoryId: 'new'),
    );
    await tester.pumpAndSettle();
    await tester.pump();
    await _expectChipOnSpine(tester, '1996');
  });

  testWidgets('390 read top year chip is not clipped by the list', (
    tester,
  ) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.binding.setSurfaceSize(const Size(390, 844));
    await tester.pumpWidget(
      _host(
        [_story('older', 1968, 'Older'), _story('new', 1996, 'Newest')],
        density: FamilyThreadDensity.read,
        focusStoryId: 'new',
      ),
    );
    await tester.pumpAndSettle();
    await tester.pump();

    final view = tester.getRect(find.byType(ThreadView));
    final chip = tester.getRect(find.widgetWithText(YearChip, '1968'));
    final row = tester.getRect(find.byKey(const ValueKey('older')));
    if (row.top >= view.top) {
      expect(chip.top, greaterThanOrEqualTo(view.top - 0.5));
    }
    expect(chip.height, closeTo(YearChip.unfocusedHeight, 1));
  });

  testWidgets('pointer cancel on a year chip does not fire onBeat', (
    tester,
  ) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.binding.setSurfaceSize(const Size(1280, 900));
    var beats = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: albumTheme(),
        home: Scaffold(
          body: ThreadView(
            stories: [
              _story('old', 1984, 'Older'),
              _story('new', 1996, 'Newest'),
            ],
            focusStoryId: 'old',
            onBeat: (_, {required bool focused}) => beats++,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final gesture = await tester.startGesture(
      tester.getCenter(find.widgetWithText(YearChip, '1996')),
    );
    await gesture.cancel();
    await tester.pump();
    expect(beats, 0);
  });

  testWidgets('dragging from a year chip does not fire onBeat', (tester) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.binding.setSurfaceSize(const Size(1280, 900));
    var beats = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: albumTheme(),
        home: Scaffold(
          body: ThreadView(
            stories: [
              _story('old', 1984, 'Older'),
              _story('new', 1996, 'Newest'),
            ],
            focusStoryId: 'old',
            onBeat: (_, {required bool focused}) => beats++,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final start = tester.getCenter(find.widgetWithText(YearChip, '1996'));
    final gesture = await tester.startGesture(start);
    await gesture.moveBy(const Offset(0, 120));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(beats, 0);
  });

  testWidgets('non-matching overview keeps one hollow dot and no node', (
    tester,
  ) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.binding.setSurfaceSize(const Size(1280, 900));
    await tester.pumpWidget(
      _host(
        [
          _story('eight', 1984, 'Eighties'),
          _story('nine', 1994, 'Nineties', person: 'ada'),
        ],
        density: FamilyThreadDensity.overview,
        focusStoryId: 'nine',
        filter: const ThreadFilter(personIds: {'ada'}),
      ),
    );
    await tester.pumpAndSettle();

    final row = find.byKey(const ValueKey('d1980'));
    expect(
      find.descendant(of: row, matching: find.byType(HollowDot)),
      findsOneWidget,
    );
    expect(
      find.descendant(of: row, matching: find.byType(BeatNode)),
      findsNothing,
    );
    expect(find.byType(BeatNode), findsOneWidget);
  });

  testWidgets('non-matching browse year keeps an unfocused chip', (
    tester,
  ) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.binding.setSurfaceSize(const Size(1280, 900));
    await tester.pumpWidget(
      _host(
        [
          _story('skip', 1984, 'Skipped'),
          _story('keep', 1996, 'Kept', person: 'ada'),
        ],
        focusStoryId: 'keep',
        filter: const ThreadFilter(personIds: {'ada'}),
      ),
    );
    await tester.pumpAndSettle();

    final chip = tester.widget<YearChip>(find.widgetWithText(YearChip, '1984'));
    expect(chip.focused, isFalse);
    expect(find.byType(HollowDot), findsOneWidget);
  });

  testWidgets('year chip at 200 percent stays centred on the spine', (
    tester,
  ) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.binding.setSurfaceSize(const Size(1280, 900));
    await tester.pumpWidget(
      _host(
        [_story('old', 1984, 'Older'), _story('new', 1996, 'Newest')],
        focusStoryId: 'old',
        textScaler: const TextScaler.linear(2),
      ),
    );
    await tester.pumpAndSettle();

    final view = tester.getRect(find.byType(ThreadView));
    final chip = tester.getRect(find.widgetWithText(YearChip, '1984'));
    final row = tester.getRect(find.byKey(const ValueKey('y1984')));
    expect(chip.center.dx, closeTo(view.center.dx, threadWaveAmplitude));
    expect(chip.center.dy, closeTo(row.center.dy, 1));
    expect(chip.height, greaterThan(24));
  });
}

Widget _host(
  List<Story> stories, {
  String? focusStoryId,
  FamilyThreadDensity density = FamilyThreadDensity.browse,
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
        focusStoryId: focusStoryId,
        density: density,
        filter: filter,
      ),
    ),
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

Size _sceneSize(WidgetTester tester) => tester.getSize(_sceneBandPaint);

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

Future<void> _expectChipOnSpine(WidgetTester tester, String year) async {
  final bandBox = tester.getRect(_sceneBandPaint);
  final chip = tester.getRect(find.widgetWithText(YearChip, year));
  final sceneY = chip.center.dy - bandBox.top;
  final spineX = _centerlineXAt(tester, sceneY);
  expect(spineX, isNotNull);
  expect(chip.center.dx - bandBox.left, closeTo(spineX!, 1.5));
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
    people: person == null ? const [] : [(id: person, name: person)],
  );
}
