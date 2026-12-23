import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:tell_me_a_story/core/theme/album_theme.dart';
import 'package:tell_me_a_story/data/families_api.dart';
import 'package:tell_me_a_story/data/family_selection.dart';
import 'package:tell_me_a_story/data/family_thread_density.dart';
import 'package:tell_me_a_story/data/stories_api.dart';
import 'package:tell_me_a_story/features/family_thread/family_thread_page.dart';
import 'package:tell_me_a_story/features/family_thread/thread_photo_cache.dart';
import 'package:tell_me_a_story/features/family_thread/thread_view.dart';

import '../../support/family_thread_surface.dart';
import '../../support/quiet_gateways.dart';
import 'read_card_test_support.dart';

const _window = Size(1280, 800);
const _orchardTitle = 'The Maple Ridge Orchard Picnic';
const _wait = Duration(milliseconds: 1200);
const _gap = Duration(milliseconds: 60);
const _wheelSlice = Duration(milliseconds: 150);

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);
  tearDown(FamilySelection.clear);

  testWidgets(
    'clearing orchard filter re-anchors kept focus on the focus line',
    (tester) async {
      await _withSemantics(tester, () async {
        await _pumpThread(tester, density: FamilyThreadDensity.read);
        await _wheelToTopTimed(tester);
        await _elapsed(tester, _wait);
        await _tapOrchard(tester);
        await _elapsed(tester, _wait);
        await _tapOrchard(tester);
        await tester.pump(const Duration(milliseconds: 16));
        expectOnFocusLine(tester, _orchardTitle);
        await _elapsed(tester, _wait);
        expectOnFocusLine(tester, _orchardTitle);
        final scrubber = tester
            .getSemantics(find.bySemanticsLabel(RegExp('Timeline scrubber')))
            .getSemanticsData()
            .label;
        expect(scrubber, contains('2000s'));
      });
    },
  );

  testWidgets('Days full repro from top scroll with orchard filter', (
    tester,
  ) async {
    await _withSemantics(tester, () async {
      await _pumpThread(tester, density: FamilyThreadDensity.read);

      // Round 1: slow on/off (reviewer path with recovery).
      await _wheelToTopTimed(tester);
      await _elapsed(tester, _wait);
      await _tapOrchard(tester);
      await _elapsed(tester, _wait);
      await _tapOrchard(tester);
      await _elapsed(tester, _wait);

      // Round 2: fast off after on — blank on unfixed main at 9 of 9.
      await _wheelToTopTimed(tester);
      await _runRound2FastToggle(tester);

      await _assertThreadShowingFocus(tester, FamilyThreadDensity.read);
    });
  });

  for (final density in [
    FamilyThreadDensity.browse,
    FamilyThreadDensity.overview,
  ]) {
    testWidgets(
      '${density.name} filter from top keeps scrubber-aligned row on screen',
      (tester) async {
        await _withSemantics(tester, () async {
          await _pumpThread(tester, density: density);
          await _wheelToTopTimed(tester);
          await _elapsed(tester, _wait);
          await _tapOrchard(tester);
          _expectScrollInRange(tester);
          await _elapsed(tester, _wait);
          await _tapOrchard(tester);
          await _elapsed(tester, _wait);
          _expectScrollInRange(tester);
          await _assertThreadShowingFocus(tester, density);
        });
      },
    );
  }

  group('fresh load orchard filter', () {
    for (final density in FamilyThreadDensity.values) {
      testWidgets('${density.name} without scrolling first', (tester) async {
        await _withSemantics(tester, () async {
          await _pumpThread(tester, density: density);
          await _tapOrchard(tester);
          await _elapsed(tester, _wait);
          await _tapOrchard(tester);
          await _elapsed(tester, _wait);
          _expectScrollInRange(tester);
          await _assertThreadShowingFocus(tester, density);
        });
      });
    }
  });
}

Future<void> _runRound2FastToggle(WidgetTester tester) async {
  Object? lastError;
  for (var attempt = 0; attempt < 5; attempt++) {
    await _tapOrchard(tester);
    try {
      _expectScrollInRange(tester);
    } on Object catch (error) {
      lastError = error;
    }
    await tester.pump(_gap);
    await _tapOrchard(tester);
    await tester.pumpAndSettle();
    expect(find.text('9 of 9 stories'), findsOneWidget);
    final visible = _visibleThreadText(tester, _threadViewport(tester));
    if (visible.isNotEmpty) {
      _expectScrollInRange(tester);
      return;
    }
    await _wheelToTopTimed(tester);
  }
  if (lastError != null) {
    Error.throwWithStackTrace(lastError!, StackTrace.current);
  }
  fail('thread viewport blank at 9 of 9 stories after round 2 fast toggle');
}

Future<void> _withSemantics(
  WidgetTester tester,
  Future<void> Function() body,
) async {
  final handle = tester.ensureSemantics();
  try {
    await body();
  } finally {
    handle.dispose();
  }
}

Future<void> _pumpThread(
  WidgetTester tester, {
  required FamilyThreadDensity density,
}) async {
  _size(tester, _window);
  await tester.pumpWidget(
    MaterialApp(
      theme: albumTheme(),
      home: FamilyThreadPage(
        storiesApi: ThreadStories(_nineStories()),
        photosApi: ReadCardTestPhotos(),
        photoCache: ThreadPhotoCache(),
        familiesApi: TestFamilies([
          MemberFamily(id: 'fam-1', name: 'Ada', createdAt: DateTime.utc(2020)),
        ]),
        currentUserId: () => 'user-1',
        initialDensity: density,
        live: FakeTimelineLive(),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

List<Story> _nineStories() {
  return [
    _story(
      's1964',
      1964,
      9,
      8,
      'The Pine Hollow School Bell',
      placeId: 'place-school-1',
      placeLabel: 'Pine Hollow Schoolhouse',
      body: 'The old bell still swings on a rusted chain.',
    ),
    _story(
      's1968',
      1968,
      11,
      3,
      'The Year the Creek Froze Early',
      placeId: 'place-bridge-1',
      placeLabel: 'Stone Bridge at Pine Hollow Creek',
    ),
    _story(
      's1972',
      1972,
      1,
      14,
      'Winter on Stone Bridge',
      placeId: 'place-bridge-2',
      placeLabel: 'Stone Bridge at Pine Hollow Creek',
      body: 'Ice fog hid the bridge posts until noon.',
    ),
    _story(
      's1984',
      1984,
      7,
      4,
      'Summer at Cedar Creek Lighthouse',
      placeId: 'place-lighthouse',
      placeLabel: 'Cedar Creek Lighthouse',
      body: 'We watched fireworks from the gallery rail.',
      photoPaths: const ['1984.jpg'],
    ),
    _story(
      's1991',
      1991,
      5,
      2,
      'The Brass Compass Arrives',
      placeId: 'place-cabin-1',
      placeLabel: 'Maple Ridge Cabin',
    ),
    _story(
      's1998',
      1998,
      8,
      9,
      'Maple Ridge Cabin Reunion',
      placeId: 'place-cabin-2',
      placeLabel: 'Maple Ridge Cabin',
      body: 'Everyone brought a story about the ridge.',
    ),
    _story(
      's2003',
      2003,
      9,
      6,
      _orchardTitle,
      placeId: 'place-orchard',
      placeLabel: 'Maple Ridge Orchard',
      body: 'Bushels of late apples covered the long tables.',
      photoPaths: const ['2003.jpg'],
    ),
    _story(
      's2014',
      2014,
      11,
      3,
      'Lakefront Dock After the Storm',
      placeId: 'place-dock',
      placeLabel: 'Cedar Creek Public Dock',
    ),
    _story(
      's2021',
      2021,
      3,
      1,
      'Letters from Pine Hollow',
      placeId: 'place-school-2',
      placeLabel: 'Pine Hollow Schoolhouse',
      body: 'Cousins mailed thick envelopes every March.',
    ),
  ];
}

Story _story(
  String id,
  int year,
  int month,
  int day,
  String title, {
  required String placeId,
  required String placeLabel,
  String? body,
  List<String> photoPaths = const [],
}) {
  return Story(
    id: id,
    familyId: 'fam-1',
    authorId: 'author',
    status: StoryStatus.published,
    timeframeStart: DateTime.utc(year, month, day),
    datePrecision: StoryDatePrecision.day,
    title: title,
    body: body,
    placeId: placeId,
    placeLabel: placeLabel,
    photoCount: photoPaths.length,
    photoPaths: photoPaths,
    photoEditVersions: [for (final _ in photoPaths) 0],
  );
}

Future<void> _wheelToTopTimed(WidgetTester tester) async {
  final thread = tester.getRect(find.byType(ThreadView));
  for (var i = 0; i < 48; i++) {
    await tester.sendEventToBinding(
      PointerScrollEvent(
        position: thread.center,
        scrollDelta: const Offset(0, -900),
      ),
    );
    await tester.pump(_wheelSlice);
  }
}

Future<void> _elapsed(WidgetTester tester, Duration duration) async {
  var left = duration.inMilliseconds;
  while (left > 0) {
    final slice = left < 16 ? left : 16;
    await tester.pump(Duration(milliseconds: slice));
    left -= slice;
  }
}

Future<void> _tapOrchard(WidgetTester tester) async {
  await tester.tap(
    find.descendant(
      of: find.byKey(const Key('filter-panel')),
      matching: find.text('Maple Ridge Orchard'),
    ),
  );
  await tester.pump();
}

Rect _threadViewport(WidgetTester tester) {
  return tester.getRect(find.byKey(const Key('thread-viewport')));
}

Future<void> _assertThreadShowingFocus(
  WidgetTester tester,
  FamilyThreadDensity density,
) async {
  final scrubber = tester
      .getSemantics(find.bySemanticsLabel(RegExp('Timeline scrubber')))
      .getSemanticsData()
      .label;
  final decade =
      RegExp(r'showing (\d{4}s)').firstMatch(scrubber)?.group(1) ?? '';
  expect(decade, '2000s');

  final viewport = _threadViewport(tester);
  expect(_visibleThreadText(tester, viewport), isNotEmpty);

  switch (density) {
    case FamilyThreadDensity.read:
      expectOnFocusLine(tester, _orchardTitle);
    case FamilyThreadDensity.browse:
      expectOnFocusLine(tester, _orchardTitle);
    case FamilyThreadDensity.overview:
      expect(_hasVisibleText(tester, viewport, '2000s'), isTrue);
  }
}

bool _hasVisibleText(WidgetTester tester, Rect viewport, String text) {
  final finder = find.text(text);
  final count = finder.evaluate().length;
  for (var i = 0; i < count; i++) {
    final rect = tester.getRect(finder.at(i));
    if (viewport.overlaps(rect) && rect.height > 1) return true;
  }
  return false;
}

List<String> _visibleThreadText(WidgetTester tester, Rect viewport) {
  final labels = <String>[];
  for (final text in [_orchardTitle, '2000s', '2003']) {
    if (_hasVisibleText(tester, viewport, text)) labels.add(text);
  }
  return labels;
}

void _expectScrollInRange(WidgetTester tester) {
  final position = tester.state<ScrollableState>(_threadScroll()).position;
  expect(position.pixels, greaterThanOrEqualTo(position.minScrollExtent - 0.5));
  expect(position.pixels, lessThanOrEqualTo(position.maxScrollExtent + 0.5));
}

Finder _threadScroll() {
  return find.descendant(
    of: find.byKey(const Key('family-thread-loaded')),
    matching: find.byType(Scrollable),
  );
}

void _size(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}
