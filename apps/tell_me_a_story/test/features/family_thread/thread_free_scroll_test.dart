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
import 'package:tell_me_a_story/features/family_thread/chip_connector.dart';
import 'package:tell_me_a_story/features/family_thread/family_thread_page.dart';
import 'package:tell_me_a_story/features/family_thread/jump_to_year_button.dart';
import 'package:tell_me_a_story/features/family_thread/jump_to_year_dialog.dart';
import 'package:tell_me_a_story/features/family_thread/stitch_ring.dart';
import 'package:tell_me_a_story/features/family_thread/thread_beat_tile.dart';
import 'package:tell_me_a_story/features/family_thread/thread_row_metrics.dart';
import 'package:tell_me_a_story/features/family_thread/thread_view.dart';
import 'package:tell_me_a_story/features/family_thread/year_chip.dart';

import '../../support/family_thread_surface.dart';
import '../../support/quiet_gateways.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);
  tearDown(FamilySelection.clear);

  for (final density in FamilyThreadDensity.values) {
    testWidgets('scroll offset stays put after rest in ${density.name}', (
      tester,
    ) async {
      await _pumpThread(tester, density: density);
      await _dragTowardOlder(tester);
      await tester.pump();
      final rested = _offset(tester);
      await tester.pump(const Duration(milliseconds: 150));
      expect(_offset(tester), closeTo(rested, 0.5));
      await tester.pump(const Duration(milliseconds: 200));
      expect(_offset(tester), closeTo(rested, 0.5));
    });
  }

  testWidgets(
    'highlight tracks the nearest beat with paint only and no row-height change',
    (tester) async {
      await _pumpThread(tester);
      final newestHeight = _tileHeight(tester, 'Newest');
      final midHeight = _tileHeight(tester, 'Mid');
      expect(_chipFill(tester, 2004), albumTerracotta);
      expect(_connectorColor(tester, 2004), albumTerracotta);

      await _dragUntilChip(tester, 1996);
      await tester.pump();

      expect(_chipFill(tester, 1996), albumTerracotta);
      expect(_chipLabel(tester, 1996), albumWhite);
      expect(_connectorColor(tester, 1996), albumTerracotta);
      expect(_chipFill(tester, 2004), isNot(albumTerracotta));
      expect(_fadeOpacity(tester, 'Mid'), 1);
      expect(find.widgetWithText(ThreadBeatTile, 'Newest'), findsOneWidget);
      expect(_tileHeight(tester, 'Newest'), closeTo(newestHeight, 0.5));
      expect(_tileHeight(tester, 'Mid'), closeTo(midHeight, 0.5));

      final rested = _offset(tester);
      await tester.pump(const Duration(milliseconds: 150));
      expect(_offset(tester), closeTo(rested, 0.5));
      expect(_tileHeight(tester, 'Newest'), closeTo(newestHeight, 0.5));
      expect(_tileHeight(tester, 'Mid'), closeTo(midHeight, 0.5));
    },
  );

  testWidgets(
    'overview free-scroll paints one stitch ring on a highlighted decade',
    (tester) async {
      await _pumpThread(tester, density: FamilyThreadDensity.overview);
      await _dragUntilOverviewRing(tester, 1990);
      expect(_overviewDecadeRings(tester, 1990), findsOneWidget);
    },
  );

  testWidgets('image fade is 100 60 30 from the highlight and skips text', (
    tester,
  ) async {
    await _pumpThread(
      tester,
      stories: [
        threadStory('far', 1970, 'Far'),
        threadStory('near', 1980, 'Near'),
        threadStory('mid', 1996, 'Mid'),
        threadStory('new', 2004, 'Newest'),
      ],
    );
    await _dragUntilChip(tester, 1996);
    await tester.pump();

    expect(_fadeOpacity(tester, 'Mid'), 1);
    expect(_fadeOpacity(tester, 'Near'), threadImageOpacityNear);
    expect(_fadeOpacity(tester, 'Far'), threadImageOpacityFar);
    expect(_titleColor(tester, 'Far'), albumInkDim);
  });

  testWidgets('dial chip follows highlight without persist until 150ms rest', (
    tester,
  ) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.binding.setSurfaceSize(const Size(1280, 900));
    final store = _MemoryStore();
    await tester.pumpWidget(_page(store));
    await tester.pumpAndSettle();
    expect(_scrubberChip(tester), '2000s');

    await _dragUntilChip(tester, 1996);
    await tester.pump();
    expect(store.writes, isEmpty);
    await tester.pump(const Duration(milliseconds: 100));
    expect(store.writes, isEmpty);
    await tester.pump(const Duration(milliseconds: 100));
    expect(_scrubberChip(tester), '1990s');
    final held = _offset(tester);

    await tester.pump(const Duration(milliseconds: 150));
    expect(store.writes, isNotEmpty);
    expect(store.writes.last.state.storyId, 'mid');
    expect(_offset(tester), closeTo(held, 0.5));
    expect(find.text('Newest'), findsWidgets);
  });

  testWidgets('arrow keys still centre and expand', (tester) async {
    await _pumpThread(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.pumpAndSettle();
    expectOnFocusLine(tester, 'Mid');
    expect(_chipFill(tester, 1996), albumTerracotta);
  });

  testWidgets('home and end still centre', (tester) async {
    await _pumpThread(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.home);
    await tester.pumpAndSettle();
    expectOnFocusLine(tester, 'Old');
    await tester.sendKeyEvent(LogicalKeyboardKey.end);
    await tester.pumpAndSettle();
    expectOnFocusLine(tester, 'Newest');
  });

  testWidgets('reduced motion arrow jump is instant and centred', (
    tester,
  ) async {
    await _pumpThread(tester, animations: false);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.pump();
    expectOnFocusLine(tester, 'Mid');
  });

  testWidgets('jump to year still centres the matching story', (tester) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.binding.setSurfaceSize(const Size(1280, 900));
    await tester.pumpWidget(_page(_MemoryStore()));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(JumpToYearButton));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.descendant(
        of: find.byType(JumpToYearDialog),
        matching: find.byType(TextField),
      ),
      '1996',
    );
    await tester.tap(find.text('Go'));
    await tester.pumpAndSettle();
    expectOnFocusLine(tester, 'Mid');
  });
}

Future<void> _pumpThread(
  WidgetTester tester, {
  FamilyThreadDensity density = FamilyThreadDensity.browse,
  List<Story>? stories,
  bool animations = true,
}) async {
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.binding.setSurfaceSize(const Size(1280, 900));
  await tester.pumpWidget(
    _threadHost(
      stories ??
          [
            threadStory('old', 1980, 'Old'),
            threadStory('mid', 1996, 'Mid'),
            threadStory('new', 2004, 'Newest'),
          ],
      density: density,
      animations: animations,
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _dragTowardOlder(WidgetTester tester) async {
  final gesture = await tester.startGesture(_scrollCenter(tester));
  await gesture.moveBy(const Offset(0, 180));
  await tester.pump(const Duration(milliseconds: 70));
  await gesture.moveBy(const Offset(0, 1));
  await tester.pump(const Duration(milliseconds: 70));
  await gesture.up();
}

Finder _overviewDecadeRings(WidgetTester tester, int decadeStart) {
  final tile = find.ancestor(
    of: find.text('${decadeStart}s'),
    matching: find.byType(ThreadBeatTile),
  );
  return find.descendant(of: tile, matching: find.byType(StitchRing));
}

Future<void> _dragUntilOverviewRing(
  WidgetTester tester,
  int decadeStart,
) async {
  final gesture = await tester.startGesture(_scrollCenter(tester));
  for (var step = 0; step < 60; step++) {
    if (tester.any(_overviewDecadeRings(tester, decadeStart))) break;
    await gesture.moveBy(const Offset(0, 12));
    await tester.pump();
  }
  expect(_overviewDecadeRings(tester, decadeStart), findsOneWidget);
  await gesture.up();
}

Future<void> _dragUntilChip(WidgetTester tester, int year) async {
  final gesture = await tester.startGesture(_scrollCenter(tester));
  for (var step = 0; step < 60; step++) {
    if (_chipFill(tester, year) == albumTerracotta) break;
    await gesture.moveBy(const Offset(0, 12));
    await tester.pump();
  }
  expect(_chipFill(tester, year), albumTerracotta);
  await gesture.up();
}

double _offset(WidgetTester tester) {
  return tester.state<ScrollableState>(_threadScroll()).position.pixels;
}

Finder _threadScroll() {
  return find.descendant(
    of: find.byType(ThreadView),
    matching: find.byType(Scrollable),
  );
}

Offset _scrollCenter(WidgetTester tester) {
  return tester.getCenter(_threadScroll());
}

double _tileHeight(WidgetTester tester, String title) {
  return tester.getSize(find.widgetWithText(ThreadBeatTile, title)).height;
}

Color? _chipFill(WidgetTester tester, int year) {
  final chip = find.widgetWithText(YearChip, '$year');
  final box = tester.widget<AnimatedContainer>(
    find.descendant(of: chip, matching: find.byType(AnimatedContainer)),
  );
  return (box.decoration as BoxDecoration?)?.color;
}

Color? _chipLabel(WidgetTester tester, int year) {
  return tester.widget<Text>(find.text('$year')).style?.color;
}

Color? _connectorColor(WidgetTester tester, int year) {
  final chip = tester.getRect(find.widgetWithText(YearChip, '$year'));
  Color? found;
  for (final element in find.byType(ChipConnector).evaluate()) {
    final rect = tester.getRect(find.byWidget(element.widget));
    if ((rect.center.dy - chip.center.dy).abs() > 8) continue;
    final box = tester.widget<AnimatedContainer>(
      find.descendant(
        of: find.byWidget(element.widget),
        matching: find.byType(AnimatedContainer),
      ),
    );
    found = (box.decoration as BoxDecoration?)?.color;
  }
  return found;
}

double _fadeOpacity(WidgetTester tester, String title) {
  final tile = find.widgetWithText(ThreadBeatTile, title);
  final fade = find.descendant(of: tile, matching: find.byType(FadeTransition));
  expect(fade, findsWidgets);
  return tester.widget<FadeTransition>(fade.first).opacity.value;
}

Color? _titleColor(WidgetTester tester, String title) {
  return tester.widget<Text>(find.text(title)).style?.color;
}

String _scrubberChip(WidgetTester tester) {
  return tester
      .widget<Text>(
        find.descendant(
          of: find.byKey(const Key('scrubber-handle')),
          matching: find.byType(Text),
        ),
      )
      .data!;
}

Widget _threadHost(
  List<Story> stories, {
  required FamilyThreadDensity density,
  required bool animations,
}) {
  return MaterialApp(
    theme: albumTheme(),
    builder: (context, child) {
      var data = MediaQuery.of(context);
      if (!animations) data = data.copyWith(disableAnimations: true);
      return MediaQuery(data: data, child: child!);
    },
    home: Scaffold(
      body: ThreadView(stories: stories, density: density),
    ),
  );
}

Widget _page(_MemoryStore store) {
  return MaterialApp(
    theme: albumTheme(),
    home: FamilyThreadPage(
      storiesApi: ThreadStories([
        threadStory('old', 1980, 'Old'),
        threadStory('mid', 1996, 'Mid'),
        threadStory('new', 2004, 'Newest'),
      ]),
      familiesApi: TestFamilies([
        MemberFamily(
          id: 'fam-1',
          name: 'The Mortangs',
          createdAt: DateTime.utc(2020),
        ),
      ]),
      openStateStore: store,
      currentUserId: () => 'user-1',
      live: FakeTimelineLive(),
    ),
  );
}

class _MemoryStore extends FamilyThreadOpenStateStore {
  final writes = <({String familyId, FamilyThreadOpenState state})>[];

  @override
  Future<FamilyThreadOpenState?> read({required String familyId}) async => null;

  @override
  Future<void> write({
    required String familyId,
    required FamilyThreadOpenState state,
  }) async {
    writes.add((familyId: familyId, state: state));
  }

  @override
  Future<void> remove({required String familyId}) async {}
}
