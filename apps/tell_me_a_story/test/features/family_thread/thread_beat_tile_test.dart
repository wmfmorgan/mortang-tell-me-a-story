import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:tell_me_a_story/core/theme/album_theme.dart';
import 'package:tell_me_a_story/data/stories_api.dart';
import 'package:tell_me_a_story/features/family_thread/hollow_dot.dart';
import 'package:tell_me_a_story/features/family_thread/stitch_ring.dart';
import 'package:tell_me_a_story/features/family_thread/thread_beat.dart';
import 'package:tell_me_a_story/features/family_thread/thread_beat_tile.dart';
import 'package:tell_me_a_story/features/family_thread/thread_filter.dart';
import 'package:tell_me_a_story/features/family_thread/thread_row_metrics.dart';
import 'package:tell_me_a_story/features/family_thread/year_medallion.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  testWidgets('unfocused browse row has a 64 medallion and a 2 line title', (
    tester,
  ) async {
    const title = 'The long walk home';
    await tester.pumpWidget(_host(_year(title: title)));

    expect(tester.getSize(find.byType(YearMedallion)), const Size(64, 64));
    final text = tester.widget<Text>(find.text(title));
    expect(text.maxLines, 2);
    expect(text.overflow, TextOverflow.ellipsis);
    expect(text.style?.fontSize, 18);
    expect(text.style?.fontWeight, FontWeight.w400);
    expect(text.style?.color, albumInk);
    expect(text.style?.fontFamily, contains('Newsreader'));
    expect(find.text('1996'), findsNothing);
  });

  testWidgets('browse meta joins place and people on one line', (tester) async {
    const meta = 'Austin · Ada, Ben';
    await tester.pumpWidget(
      _host(_year(title: 'Barn', place: 'Austin', people: ['Ada', 'Ben'])),
    );

    final text = tester.widget<Text>(find.text(meta));
    expect(text.maxLines, 1);
    expect(text.overflow, TextOverflow.ellipsis);
    expect(text.style?.fontSize, 12);
    expect(text.style?.color, albumInkDim);
    expect(text.style?.fontFamily, contains('SourceSans3'));
    expect(tester.getSize(find.text(meta)).height, lessThan(24));
  });

  testWidgets('a one-line browse row is 88 tall and a two-line row is 96', (
    tester,
  ) async {
    await tester.pumpWidget(_host(_year(title: 'Barn'), width: 360));
    expect(tester.getSize(find.byType(ThreadBeatTile)).height, 88);

    const title = 'Harvest carried home by wagon across the north field';
    await tester.pumpWidget(_host(_year(title: title), width: 160));
    final text = tester.widget<Text>(find.text(title));
    final painter = TextPainter(
      text: TextSpan(text: title, style: text.style),
      maxLines: text.maxLines,
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: tester.getSize(find.text(title)).width);
    expect(painter.computeLineMetrics().length, 2);
    painter.dispose();
    expect(tester.getSize(find.byType(ThreadBeatTile)).height, 96);
  });

  testWidgets('a non-matching browse year is 44 tall', (tester) async {
    await tester.pumpWidget(
      _host(
        _year(title: 'Skipped'),
        filter: const ThreadFilter(personIds: {'nobody'}),
      ),
    );

    expect(tester.getSize(find.byType(ThreadBeatTile)).height, 44);
    expect(tester.getSize(find.byType(HollowDot)), const Size(12, 12));
    expect(find.text('Skipped'), findsOneWidget);
  });

  testWidgets('a non-matching overview decade is 76 tall with decade label', (
    tester,
  ) async {
    final stories = [
      Story(
        id: 'eight',
        familyId: 'fam-1',
        authorId: 'author',
        status: StoryStatus.published,
        timeframeStart: DateTime.utc(1984, 6, 1),
        datePrecision: StoryDatePrecision.year,
        title: 'Eighties',
      ),
    ];
    await tester.pumpWidget(
      _host(
        DecadeBeat(decadeStart: 1980, stories: stories),
        filter: const ThreadFilter(personIds: {'nobody'}),
      ),
    );

    expect(tester.getSize(find.byType(ThreadBeatTile)).height, 76);
    expect(find.text('1980s'), findsOneWidget);
    final dot = tester.getRect(find.byType(HollowDot));
    final title = tester.getRect(find.text('1980s'));
    expect(title.left - dot.right, closeTo(12, 1));
  });

  testWidgets(
    'highlighted unfocused browse year uses horizontal stitch ring inset only',
    (tester) async {
      await tester.pumpWidget(
        _browseTile(distance: 1, highlightDistance: 0, title: 'Barn'),
      );

      expect(find.byType(StitchRing), findsOneWidget);
      final positioned = tester.widget<Positioned>(
        find.ancestor(
          of: find.byType(StitchRing),
          matching: find.byType(Positioned),
        ),
      );
      expect(positioned.left, -threadBrowseRingOutsetX);
      expect(positioned.right, -threadBrowseRingOutsetX);
      expect(positioned.top, 0.0);
      expect(positioned.bottom, 0.0);
    },
  );

  testWidgets(
    'highlighted compact read card has a uniform stitch ring and row pad',
    (tester) async {
      await tester.pumpWidget(
        _readTile(distance: 1, highlightDistance: 0, title: 'Barn'),
      );

      expect(find.byType(StitchRing), findsOneWidget);
      final card = tester.getRect(find.byKey(const Key('thread-compact-card')));
      final ring = tester.getRect(find.byType(StitchRing));
      const outset = threadStitchRingOutset;
      expect(ring.left, closeTo(card.left - outset, 1));
      expect(ring.top, closeTo(card.top - outset, 1));
      expect(ring.right, closeTo(card.right + outset, 1));
      expect(ring.bottom, closeTo(card.bottom + outset, 1));

      final tile = tester.getSize(find.byType(ThreadBeatTile));
      expect(tile.height, closeTo(card.height + threadCompactRowPad, 1));
    },
  );

  testWidgets('browse text sits on the side away from the band', (
    tester,
  ) async {
    await tester.pumpWidget(_host(_year(title: 'Barn'), bandOnLeft: true));
    _expectTextAwayFromBand(tester, bandOnLeft: true);

    await tester.pumpWidget(_host(_year(title: 'Barn'), bandOnLeft: false));
    _expectTextAwayFromBand(tester, bandOnLeft: false);
  });
}

void _expectTextAwayFromBand(WidgetTester tester, {required bool bandOnLeft}) {
  final medal = tester.getRect(find.byType(YearMedallion));
  final title = tester.getRect(find.text('Barn'));
  final gap = bandOnLeft ? title.left - medal.right : medal.left - title.right;
  expect(gap, closeTo(12, 1));
  expect(
    tester.widget<Text>(find.text('Barn')).textAlign,
    bandOnLeft ? TextAlign.start : TextAlign.end,
  );
}

Widget _browseTile({
  required int distance,
  required int highlightDistance,
  required String title,
  double width = 320,
  bool bandOnLeft = true,
}) {
  return MaterialApp(
    theme: albumTheme(),
    home: Scaffold(
      body: Align(
        alignment: Alignment.topLeft,
        child: SizedBox(
          width: width,
          child: ThreadBeatTile(
            beat: _year(title: title),
            columnWidth: width,
            focusStoryId: 'other',
            distance: distance,
            highlightDistance: highlightDistance,
            bandOnLeft: bandOnLeft,
          ),
        ),
      ),
    ),
  );
}

Widget _readTile({
  required int distance,
  required int highlightDistance,
  required String title,
  double width = 320,
}) {
  return MaterialApp(
    theme: albumTheme(),
    home: Scaffold(
      body: Align(
        alignment: Alignment.topLeft,
        child: SizedBox(
          width: width,
          child: ThreadBeatTile(
            beat: StoryBeat(
              story: Story(
                id: 'story',
                familyId: 'fam-1',
                authorId: 'author',
                status: StoryStatus.published,
                timeframeStart: DateTime.utc(1996, 6, 1),
                datePrecision: StoryDatePrecision.year,
                title: title,
              ),
            ),
            columnWidth: width,
            focusStoryId: 'other',
            distance: distance,
            highlightDistance: highlightDistance,
          ),
        ),
      ),
    ),
  );
}

Widget _host(
  ThreadBeat beat, {
  double width = 320,
  bool bandOnLeft = true,
  ThreadFilter filter = ThreadFilter.cleared,
}) {
  return MaterialApp(
    theme: albumTheme(),
    home: Scaffold(
      body: Align(
        alignment: Alignment.topLeft,
        child: SizedBox(
          width: width,
          child: ThreadBeatTile(
            beat: beat,
            columnWidth: width,
            focusStoryId: 'other',
            distance: 1,
            bandOnLeft: bandOnLeft,
            filter: filter,
          ),
        ),
      ),
    ),
  );
}

YearBeat _year({
  required String title,
  String? place,
  List<String> people = const [],
}) {
  return YearBeat(
    year: 1996,
    stories: [
      Story(
        id: 'story',
        familyId: 'fam-1',
        authorId: 'author',
        status: StoryStatus.published,
        timeframeStart: DateTime.utc(1996, 6, 1),
        datePrecision: StoryDatePrecision.year,
        title: title,
        placeLabel: place,
        personIds: people,
        people: [for (final name in people) (id: name, name: name)],
      ),
    ],
  );
}
