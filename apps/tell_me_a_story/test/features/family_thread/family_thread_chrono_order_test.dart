import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:tell_me_a_story/core/theme/album_theme.dart';
import 'package:tell_me_a_story/data/families_api.dart';
import 'package:tell_me_a_story/data/family_selection.dart';
import 'package:tell_me_a_story/data/stories_api.dart';
import 'package:tell_me_a_story/features/family_thread/family_thread_page.dart';
import 'package:tell_me_a_story/features/family_thread/thread_beat_tile.dart';
import 'package:tell_me_a_story/features/family_thread/time_scrubber.dart';

import '../../support/family_thread_surface.dart';
import '../../support/quiet_gateways.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);
  tearDown(FamilySelection.clear);

  final apiRows = [
    threadStory('new', 2004, 'Newest'),
    threadStory('mid', 1996, 'Tractor'),
    threadStory('old', 1980, 'Old'),
    threadStory('ancient', 1968, 'Ancient'),
  ];

  testWidgets(
    'browse orders beats oldest-at-top when API rows are newest-first',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(_host(ThreadStories([...apiRows])));
      await tester.pumpAndSettle();

      expectOnFocusLine(tester, 'Newest');
      await _key(tester, LogicalKeyboardKey.arrowUp);
      expectOnFocusLine(tester, 'Tractor');
      await _key(tester, LogicalKeyboardKey.arrowUp);
      expectOnFocusLine(tester, 'Old');
      await _key(tester, LogicalKeyboardKey.arrowUp);
      expectOnFocusLine(tester, 'Ancient');
    },
  );

  testWidgets('overview decades run 1960s to 2000s for newest-first API rows', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1280, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(_host(ThreadStories([...apiRows])));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Overview'));
    await tester.pumpAndSettle();

    expectBeatAbove(tester, '1960s', '1980s');
    expectBeatAbove(tester, '1980s', '1990s');
    expectBeatAbove(tester, '1990s', '2000s');
    expectOnFocusLine(tester, '2000s');
  });

  testWidgets('read lists stories oldest-at-top for newest-first API rows', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1280, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(_host(ThreadStories([...apiRows])));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Read'));
    await tester.pumpAndSettle();

    expectOnFocusLine(tester, 'Newest');
    await _key(tester, LogicalKeyboardKey.arrowUp);
    expectOnFocusLine(tester, 'Tractor');
    await _key(tester, LogicalKeyboardKey.arrowUp);
    expectOnFocusLine(tester, 'Old');
    await _key(tester, LogicalKeyboardKey.arrowUp);
    expectOnFocusLine(tester, 'Ancient');
  });

  testWidgets(
    'decade scrubber ticks run 1960s through 2000s for reversed rows',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(_host(ThreadStories([...apiRows])));
      await tester.pumpAndSettle();

      final ticks = find.byKey(const Key('scrubber-ticks'));
      final ancientY = tester
          .getTopLeft(find.descendant(of: ticks, matching: find.text('1960s')))
          .dy;
      final newestY = tester
          .getTopLeft(find.descendant(of: ticks, matching: find.text('2000s')))
          .dy;
      expect(ancientY, lessThan(newestY));
    },
  );
}

Future<void> _key(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyEvent(key);
  await tester.pumpAndSettle();
}

void expectBeatAbove(WidgetTester tester, String above, String below) {
  final top = tester.getRect(find.widgetWithText(ThreadBeatTile, above));
  final bottom = tester.getRect(find.widgetWithText(ThreadBeatTile, below));
  expect(top.bottom, lessThanOrEqualTo(bottom.top + 1));
}

Widget _host(ThreadStories stories) {
  return MaterialApp(
    theme: albumTheme(),
    home: FamilyThreadPage(
      storiesApi: stories,
      familiesApi: _families,
      currentUserId: () => 'user-1',
      live: FakeTimelineLive(),
    ),
  );
}

final _families = TestFamilies([
  MemberFamily(id: 'fam-1', name: 'Ada', createdAt: DateTime.utc(2020)),
]);
