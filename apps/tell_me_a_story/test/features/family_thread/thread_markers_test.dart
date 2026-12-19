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

  testWidgets('read alternating focused chip sits 16 above the card', (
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

    final card = tester.getRect(find.byType(StoryCard));
    final chip = tester.getRect(find.widgetWithText(YearChip, '1996'));
    expect(card.top - chip.center.dy, closeTo(16, 1));
    expect(
      tester.widget<YearChip>(find.widgetWithText(YearChip, '1996')).focused,
      isTrue,
    );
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
