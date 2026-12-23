import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:tell_me_a_story/core/theme/album_theme.dart';
import 'package:tell_me_a_story/data/families_api.dart';
import 'package:tell_me_a_story/data/family_thread_density.dart';
import 'package:tell_me_a_story/data/family_thread_open_state.dart';
import 'package:tell_me_a_story/data/family_thread_open_state_store.dart';
import 'package:tell_me_a_story/data/stories_api.dart';
import 'package:tell_me_a_story/features/family_thread/family_thread_page.dart';
import 'package:tell_me_a_story/features/family_thread/thread_photo_cache.dart';
import 'package:tell_me_a_story/features/family_thread/thread_view.dart';

import '../../support/family_thread_surface.dart';
import '../../support/quiet_gateways.dart';
import 'read_card_test_support.dart';

const threadFilterWindow = Size(1280, 800);
const orchardStoryTitle = 'The Maple Ridge Orchard Picnic';
const schoolBellTitle = 'The Pine Hollow School Bell';
const lighthouseTitle = 'Summer at Cedar Creek Lighthouse';

const threadFilterWait = Duration(milliseconds: 1200);
const threadFilterGap = Duration(milliseconds: 60);
const threadWheelSlice = Duration(milliseconds: 150);

Future<void> withThreadSemantics(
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

void bindThreadWindow(WidgetTester tester) {
  tester.view.physicalSize = threadFilterWindow;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

class FilterTestOpenStore extends FamilyThreadOpenStateStore {
  FilterTestOpenStore(this.openStoryId, {this.density});

  final String? openStoryId;
  final FamilyThreadDensity? density;
  final writes = <FamilyThreadOpenState>[];

  @override
  Future<FamilyThreadOpenState?> read({required String familyId}) async {
    final id = openStoryId;
    if (id == null) return null;
    return FamilyThreadOpenState(
      density: density ?? FamilyThreadDensity.browse,
      storyId: id,
    );
  }

  @override
  Future<void> write({
    required String familyId,
    required FamilyThreadOpenState state,
  }) async {
    writes.add(state);
  }

  @override
  Future<void> remove({required String familyId}) async {}
}

Future<void> pumpNineStoryThread(
  WidgetTester tester, {
  required FamilyThreadDensity density,
  String? openStoryId,
  FamilyThreadOpenStateStore? openStateStore,
}) async {
  bindThreadWindow(tester);
  final store = openStateStore ?? FilterTestOpenStore(openStoryId);
  await tester.pumpWidget(
    MaterialApp(
      theme: albumTheme(),
      home: FamilyThreadPage(
        storiesApi: ThreadStories(nineDayPrecisionStories()),
        photosApi: ReadCardTestPhotos(),
        photoCache: ThreadPhotoCache(),
        familiesApi: TestFamilies([
          MemberFamily(id: 'fam-1', name: 'Ada', createdAt: DateTime.utc(2020)),
        ]),
        currentUserId: () => 'user-1',
        initialDensity: density,
        openStateStore: store,
        live: FakeTimelineLive(),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

List<Story> nineDayPrecisionStories() {
  return [
    threadFilterStory(
      's1964',
      1964,
      9,
      8,
      schoolBellTitle,
      placeId: 'place-school-1',
      placeLabel: 'Pine Hollow Schoolhouse',
      body: 'The old bell still swings on a rusted chain.',
    ),
    threadFilterStory(
      's1968',
      1968,
      11,
      3,
      'The Year the Creek Froze Early',
      placeId: 'place-bridge-1',
      placeLabel: 'Stone Bridge at Pine Hollow Creek',
    ),
    threadFilterStory(
      's1972',
      1972,
      1,
      14,
      'Winter on Stone Bridge',
      placeId: 'place-bridge-2',
      placeLabel: 'Stone Bridge at Pine Hollow Creek',
      body: 'Ice fog hid the bridge posts until noon.',
    ),
    threadFilterStory(
      's1984',
      1984,
      7,
      4,
      lighthouseTitle,
      placeId: 'place-lighthouse',
      placeLabel: 'Cedar Creek Lighthouse',
      body: 'We watched fireworks from the gallery rail.',
      photoPaths: const ['1984.jpg'],
    ),
    threadFilterStory(
      's1991',
      1991,
      5,
      2,
      'The Brass Compass Arrives',
      placeId: 'place-cabin-1',
      placeLabel: 'Maple Ridge Cabin',
    ),
    threadFilterStory(
      's1998',
      1998,
      8,
      9,
      'Maple Ridge Cabin Reunion',
      placeId: 'place-cabin-2',
      placeLabel: 'Maple Ridge Cabin',
      body: 'Everyone brought a story about the ridge.',
    ),
    threadFilterStory(
      's2003',
      2003,
      9,
      6,
      orchardStoryTitle,
      placeId: 'place-orchard',
      placeLabel: 'Maple Ridge Orchard',
      body: 'Bushels of late apples covered the long tables.',
      photoPaths: const ['2003.jpg'],
    ),
    threadFilterStory(
      's2014',
      2014,
      11,
      3,
      'Lakefront Dock After the Storm',
      placeId: 'place-dock',
      placeLabel: 'Cedar Creek Public Dock',
    ),
    threadFilterStory(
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

Story threadFilterStory(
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

Future<void> restOnOldestAfterScroll(WidgetTester tester) async {
  await wheelThreadToTop(tester);
  await elapsed(tester, threadFilterWait);
  expectScrubberDecade(tester, '1960s');
}

Future<void> wheelThreadToTop(WidgetTester tester) async {
  final thread = tester.getRect(find.byType(ThreadView));
  for (var i = 0; i < 48; i++) {
    await tester.sendEventToBinding(
      PointerScrollEvent(
        position: thread.center,
        scrollDelta: const Offset(0, -900),
      ),
    );
    await tester.pump(threadWheelSlice);
  }
  await tester.pumpAndSettle();
}

Future<void> elapsed(WidgetTester tester, Duration duration) async {
  var left = duration.inMilliseconds;
  while (left > 0) {
    final slice = left < 16 ? left : 16;
    await tester.pump(Duration(milliseconds: slice));
    left -= slice;
  }
}

Future<void> tapMapleRidgeOrchardFilter(WidgetTester tester) async {
  await tester.tap(
    find.descendant(
      of: find.byKey(const Key('filter-panel')),
      matching: find.text('Maple Ridge Orchard'),
    ),
  );
  await tester.pump();
}

Future<void> enterThreadSearch(WidgetTester tester, String query) async {
  final field = find.descendant(
    of: find.byKey(const Key('filter-panel')),
    matching: find.byType(TextField),
  );
  await tester.enterText(field, query);
  await tester.pump();
}

void expectThreadScrollInRange(WidgetTester tester) {
  final position = tester.state<ScrollableState>(threadScrollFinder()).position;
  expect(position.pixels, greaterThanOrEqualTo(position.minScrollExtent - 0.5));
  expect(position.pixels, lessThanOrEqualTo(position.maxScrollExtent + 0.5));
}

Finder threadScrollFinder() {
  return find.descendant(
    of: find.byKey(const Key('family-thread-loaded')),
    matching: find.byType(Scrollable),
  );
}

String scrubberDecade(WidgetTester tester) {
  final scrubber = tester
      .getSemantics(find.bySemanticsLabel(RegExp('Timeline scrubber')))
      .getSemanticsData()
      .label;
  return RegExp(r'showing (\d{4}s)').firstMatch(scrubber)?.group(1) ?? '';
}

void expectScrubberDecade(WidgetTester tester, String decade) {
  expect(scrubberDecade(tester), decade);
}

void expectFocusedAnnouncement(WidgetTester tester, String fragment) {
  expect(find.bySemanticsLabel(RegExp('Focused .*$fragment')), findsWidgets);
}

Rect threadViewportRect(WidgetTester tester) {
  return tester.getRect(find.byKey(const Key('thread-viewport')));
}

bool threadTextVisibleInViewport(
  WidgetTester tester,
  Rect viewport,
  String text,
) {
  final finder = find.text(text);
  final count = finder.evaluate().length;
  for (var i = 0; i < count; i++) {
    final rect = tester.getRect(finder.at(i));
    if (viewport.overlaps(rect) && rect.height > 1) return true;
  }
  return false;
}

Future<void> bringStoryToFocusLine(WidgetTester tester, String marker) async {
  final thread = find.byType(ThreadView);
  for (var step = 0; step < 72; step++) {
    final hits = find.descendant(
      of: thread,
      matching: find.textContaining(marker),
    );
    if (hits.evaluate().isNotEmpty) {
      final view = tester.getRect(thread);
      final rect = tester.getRect(hits.first);
      if ((rect.center.dy - view.center.dy).abs() < 48) {
        await tester.tap(hits.first);
        await tester.pumpAndSettle();
        return;
      }
    }
    await tester.sendEventToBinding(
      PointerScrollEvent(
        position: tester.getRect(thread).center,
        scrollDelta: const Offset(0, -140),
      ),
    );
    await tester.pump(threadWheelSlice);
  }
  fail('could not bring $marker to the focus line');
}

Future<void> focusReadStory(WidgetTester tester, String title) async {
  await bringStoryToFocusLine(tester, title);
}

Future<void> focusBrowseYear(WidgetTester tester, String label) async {
  await bringStoryToFocusLine(tester, label);
}

Future<void> assertOrchardFocusOnScreen(
  WidgetTester tester,
  FamilyThreadDensity density,
) async {
  expectScrubberDecade(tester, '2000s');
  final viewport = threadViewportRect(tester);
  switch (density) {
    case FamilyThreadDensity.read:
    case FamilyThreadDensity.browse:
      expect(
        threadTextVisibleInViewport(tester, viewport, orchardStoryTitle),
        isTrue,
      );
      expectOnFocusLine(tester, orchardStoryTitle);
    case FamilyThreadDensity.overview:
      expect(threadTextVisibleInViewport(tester, viewport, '2000s'), isTrue);
  }
}

void expectMarkerOnFocusLine(WidgetTester tester, String fragment) {
  final view = tester.getRect(find.byType(ThreadView));
  final hit = find.descendant(
    of: find.byType(ThreadView),
    matching: find.textContaining(fragment),
  );
  expect(hit, findsWidgets);
  final rect = tester.getRect(hit.first);
  expect(rect.center.dy, closeTo(view.center.dy, 56));
}

void threadFilterSetUpAll() {
  GoogleFonts.config.allowRuntimeFetching = false;
}
