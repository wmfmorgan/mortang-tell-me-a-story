import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:tell_me_a_story/core/theme/album_theme.dart';
import 'package:tell_me_a_story/data/families_api.dart';
import 'package:tell_me_a_story/data/family_selection.dart';
import 'package:tell_me_a_story/data/family_thread_density.dart';
import 'package:tell_me_a_story/data/stories_api.dart';
import 'package:tell_me_a_story/features/family_thread/family_thread_page.dart';
import 'package:tell_me_a_story/features/family_thread/thread_band.dart';
import 'package:tell_me_a_story/features/family_thread/thread_filter.dart';
import 'package:tell_me_a_story/features/family_thread/year_chip.dart';

import '../../support/family_thread_surface.dart';
import '../../support/quiet_gateways.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);
  tearDown(FamilySelection.clear);

  testWidgets(
    'filter section toggle and resize do not throw during band layout',
    (tester) async {
      final widths = [1280.0, 900.0, 720.0, 390.0];
      for (final density in FamilyThreadDensity.values) {
        final label = switch (density) {
          FamilyThreadDensity.overview => 'Decades',
          FamilyThreadDensity.browse => 'Days',
          FamilyThreadDensity.read => 'Years',
        };
        await _exerciseLayoutStress(
          tester,
          density: density,
          densityKey: Key('density-segment-$label'),
          filter: const ThreadFilter(personIds: {'ada'}),
          widths: widths,
        );
      }
    },
  );
}

Future<void> _exerciseLayoutStress(
  WidgetTester tester, {
  required FamilyThreadDensity density,
  required Key densityKey,
  required ThreadFilter filter,
  required List<double> widths,
}) async {
  final stories = _manyStories();
  _bindSurface(tester, Size(widths.first, 1024));
  await tester.pumpWidget(_pageHost(stories, filter: filter, density: density));
  await tester.pumpAndSettle();

  await _scrollToMiddle(tester);
  await _pumpFrames(tester, 6);

  await tester.tap(find.byKey(const Key('filter-section-arrow')));
  await _pumpFrames(tester, 24);

  await tester.tap(find.byKey(const Key('filter-section-arrow')));
  await _pumpFrames(tester, 24);

  for (final width in widths) {
    _bindSurface(tester, Size(width, width >= 800 ? 1024 : 844));
    await _pumpFrames(tester, 32);
  }

  if (density != FamilyThreadDensity.browse) {
    await tester.tap(find.byKey(densityKey));
    await _pumpFrames(tester, 32);
  }

  await tester.pumpAndSettle();
  expect(find.byKey(const ValueKey('thread-scene-band')), findsOneWidget);
  expect(_scenePath(tester), isNotNull);
  if (density != FamilyThreadDensity.overview) {
    await _expectVisibleYearChipsAligned(tester);
  }
}

Future<void> _pumpFrames(WidgetTester tester, int count) async {
  for (var frame = 0; frame < count; frame++) {
    await tester.pump();
    _expectNoNullCheck(tester.takeException());
  }
}

void _expectNoNullCheck(Object? exception) {
  if (exception == null) return;
  final text = exception.toString();
  expect(
    text.contains('Null check operator used on a null value'),
    isFalse,
    reason: text,
  );
  Error.throwWithStackTrace(exception, StackTrace.current);
}

Future<void> _scrollToMiddle(WidgetTester tester) async {
  final scrollable = find.descendant(
    of: find.byKey(const Key('family-thread-loaded')),
    matching: find.byType(Scrollable),
  );
  expect(scrollable, findsOneWidget);
  final state = tester.state<ScrollableState>(scrollable);
  state.position.jumpTo(state.position.maxScrollExtent / 2);
  await tester.pump();
}

Finder get _sceneBandPaint => find.descendant(
  of: find.byKey(const ValueKey('thread-scene-band')),
  matching: find.byType(CustomPaint),
);

ThreadSceneBandPainter _scenePainter(WidgetTester tester) {
  final widget = tester.widget<CustomPaint>(_sceneBandPaint);
  return widget.painter! as ThreadSceneBandPainter;
}

Path? _scenePath(WidgetTester tester) {
  final size = tester.getSize(_sceneBandPaint);
  return _scenePainter(tester).debugCenterline(size);
}

Future<void> _expectVisibleYearChipsAligned(WidgetTester tester) async {
  final bandBox = tester.getRect(_sceneBandPaint);
  final chips = find.byType(YearChip);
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
      closeTo(spineX!, 2),
      reason: 'YearChip $year',
    );
    checked++;
  }
  expect(checked, greaterThanOrEqualTo(1));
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

Size _sceneSize(WidgetTester tester) => tester.getSize(_sceneBandPaint);

List<Story> _manyStories() {
  return [
    for (var year = 1700; year < 2010; year += 2)
      _story(
        's$year',
        year,
        'Story $year',
        people: [_person('ada', 'Alexandra')],
      ),
    _story('chip1', 1984, 'Picnic', people: [_person('ada', 'Alexandra')]),
    _story('chip2', 1988, 'Barn', people: [_person('ben', 'Benjamin')]),
    _story('chip3', 1992, 'Market', people: [_person('cy', 'Cassandra')]),
    _story('chip4', 2001, 'Creek', people: [_person('dee', 'Dominique')]),
    _story('chip5', 2004, 'Mill', people: [_person('eve', 'Evangeline')]),
  ];
}

void _bindSurface(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Widget _pageHost(
  List<Story> stories, {
  ThreadFilter filter = ThreadFilter.cleared,
  FamilyThreadDensity? density,
}) {
  return MaterialApp(
    theme: albumTheme(),
    home: FamilyThreadPage(
      storiesApi: ThreadStories(stories),
      familiesApi: TestFamilies([
        MemberFamily(id: 'fam-1', name: 'Ada', createdAt: DateTime.utc(2020)),
      ]),
      currentUserId: () => 'user-1',
      initialFilter: filter,
      initialDensity: density,
      live: FakeTimelineLive(),
    ),
  );
}

Story _story(
  String id,
  int year,
  String title, {
  List<({String id, String name})> people = const [],
}) {
  return Story(
    id: id,
    familyId: 'fam-1',
    authorId: 'author',
    status: StoryStatus.published,
    timeframeStart: DateTime.utc(year, 6, 1),
    datePrecision: StoryDatePrecision.year,
    title: title,
    personIds: [for (final person in people) person.id],
    people: people,
  );
}

({String id, String name}) _person(String id, String name) =>
    (id: id, name: name);
