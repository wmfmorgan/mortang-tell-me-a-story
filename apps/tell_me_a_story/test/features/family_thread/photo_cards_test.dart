import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:tell_me_a_story/core/theme/album_theme.dart';
import 'package:tell_me_a_story/data/photos_api.dart';
import 'package:tell_me_a_story/data/stories_api.dart';
import 'package:tell_me_a_story/features/family_thread/photo_cover.dart';
import 'package:tell_me_a_story/features/family_thread/photo_fan.dart';
import 'package:tell_me_a_story/features/family_thread/thread_photo.dart';
import 'package:tell_me_a_story/features/family_thread/compact_card.dart';
import 'package:tell_me_a_story/features/family_thread/story_card.dart';
import 'package:tell_me_a_story/features/family_thread/thread_beat.dart';
import 'package:tell_me_a_story/features/family_thread/thread_beat_tile.dart';
import 'package:tell_me_a_story/features/family_thread/thread_photo_cache.dart';
import 'package:tell_me_a_story/features/family_thread/thread_row_metrics.dart';

import 'read_card_test_support.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  testWidgets('one photo renders a 4:3 cover', (tester) async {
    final photos = ReadCardTestPhotos();
    await tester.pumpWidget(
      readCardHost(
        readCardStory('s', 1996, 'Picnic', paths: const ['picnic.jpg']),
        photos: () => photos,
        cache: ThreadPhotoCache(),
      ),
    );
    await tester.pumpAndSettle();

    final size = tester.getSize(find.byType(AspectRatio));
    expect(size.width / size.height, closeTo(4 / 3, 0.02));
    expect(
      tester.widget<AspectRatio>(find.byType(AspectRatio)).aspectRatio,
      4 / 3,
    );
    expect(find.byType(Image), findsOneWidget);
    expect(photos.calls, ['picnic.jpg']);
  });

  testWidgets('two photos render two prints and no chip', (tester) async {
    await _pumpFan(tester, 2);

    expect(find.byType(Image), findsNWidgets(2));
    expect(find.byKey(const Key('photo-fan-chip')), findsNothing);
    _expectPrintSize(tester, 400, 300);
  });

  testWidgets('five photos render three prints and +2', (tester) async {
    await _pumpFan(tester, 5);

    expect(find.byType(Image), findsNWidgets(3));
    expect(find.text('+2'), findsOneWidget);
    expect(tester.widget<Text>(find.text('+2')).style?.fontSize, 13);
    _expectPrintSize(tester, 400, 300);

    await _pumpFan(tester, 3);
    expect(find.byType(Image), findsNWidgets(3));
    expect(find.byKey(const Key('photo-fan-chip')), findsNothing);
  });

  testWidgets('fan alt reads Picnic, 5 photos', (tester) async {
    await _pumpFan(tester, 5);

    expect(find.bySemanticsLabel('Picnic, 5 photos'), findsOneWidget);
  });

  testWidgets('browse quote and photo beats read one label and Open story', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    try {
      await tester.pumpWidget(
        _browseSemantics(
          readCardStory(
            'h',
            1984,
            'Harvest',
            body: 'We saved the loft for the last light',
          ),
          '1984, Harvest',
        ),
      );
      _expectOneBeatLabel(tester, '1984, Harvest');
      expect(find.text('We saved the loft for the last light'), findsOneWidget);
      expect(
        find.bySemanticsLabel('We saved the loft for the last light'),
        findsNothing,
      );
      final card = tester.getRect(find.byType(StoryCard));
      final mark = tester.getRect(find.text('“'));
      expect(mark.left, closeTo(card.left + 16, 1));

      await tester.pumpWidget(
        _browseSemantics(
          readCardStory('p', 1972, 'Picnic', paths: const ['picnic.jpg']),
          '1972, Picnic, 1 photo',
          photos: ReadCardTestPhotos.new,
        ),
      );
      await tester.pump();
      _expectOneBeatLabel(tester, '1972, Picnic, 1 photo');
      expect(find.bySemanticsLabel(RegExp(r'^Picnic$')), findsNothing);
      expect(find.bySemanticsLabel(RegExp(r'^1 photo$')), findsNothing);
    } finally {
      semantics.dispose();
    }
  });

  testWidgets('read card with no photo shows the compact quote', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    try {
      await tester.pumpWidget(
        readCardHost(
          readCardStory(
            's',
            1996,
            'Picnic',
            body:
                'Rain on the roof and all along the lane until the light went',
          ),
          showBody: true,
        ),
      );

      expect(find.byKey(const Key('quote-card')), findsOneWidget);
      final mark = tester.widget<Text>(find.text('“'));
      expect(mark.style?.fontSize, 48);
      expect(mark.style?.color, albumTerracotta);
      const line =
          'Rain on the roof and all along the lane until the light went';
      final text = tester.widget<Text>(find.text(line));
      expect(text.maxLines, 2);
      expect(text.overflow, TextOverflow.ellipsis);
      expect(text.style?.fontSize, 14);
      expect(text.style?.fontStyle, FontStyle.italic);
      expect(text.style?.color, albumInk);
      expect(find.text(line), findsOneWidget);
      final quoteCard = tester.getRect(find.byKey(const Key('quote-card')));
      final markBox = tester.getRect(find.text('“'));
      expect(markBox.left, closeTo(quoteCard.left + threadBodyPad, 1));
      expect(markBox.top, greaterThanOrEqualTo(quoteCard.top));
      expect(markBox.bottom, lessThanOrEqualTo(quoteCard.bottom));
      final card = tester.getRect(find.byType(StoryCard));
      final quote = quoteCard;
      expect(quote.top, greaterThanOrEqualTo(card.top));
      expect(find.bySemanticsLabel(RegExp(line)), findsNothing);
      expect(find.bySemanticsLabel('card'), findsOneWidget);
    } finally {
      semantics.dispose();
    }
  });

  testWidgets('read card with no body shows the date and title and no quote', (
    tester,
  ) async {
    await tester.pumpWidget(
      readCardHost(readCardStory('s', 1996, 'Picnic'), showBody: true),
    );
    expect(find.byKey(const Key('compact-quote')), findsNothing);
    expect(find.text('Picnic'), findsOneWidget);
    expect(find.text('1996'), findsOneWidget);

    await tester.pumpWidget(
      MaterialApp(
        theme: albumTheme(),
        home: Scaffold(
          body: ThreadBeatTile(
            beat: StoryBeat(story: readCardStory('s', 1984, 'Harvest')),
            columnWidth: 400,
            focusStoryId: 'other',
            distance: 1,
          ),
        ),
      ),
    );
    expect(find.byKey(const Key('compact-quote')), findsNothing);
    expect(find.text('Harvest'), findsOneWidget);
    expect(find.text('1984'), findsOneWidget);
  });

  testWidgets('read quote fills the photo area above the date', (tester) async {
    await tester.pumpWidget(
      readCardHost(
        readCardStory('s', 1996, 'Picnic', body: 'Only the roof'),
        showBody: true,
      ),
    );

    final quote = tester.getRect(find.byKey(const Key('quote-card')));
    final date = tester.getRect(find.text('1996'));
    expect(quote.bottom, lessThanOrEqualTo(date.top));
  });

  testWidgets('read quote sits above the date on a no-photo card', (
    tester,
  ) async {
    await _expectReadQuoteAboveDate(tester, distance: 0, phone: false);
    await _expectReadQuoteAboveDate(tester, distance: 0, phone: true);
    await _expectReadQuoteAboveDate(tester, distance: 1, phone: false);
    await _expectReadQuoteAboveDate(tester, distance: 1, phone: true);
  });

  testWidgets('one-line read quote is as tall as a two-line quote', (
    tester,
  ) async {
    const shortLine = 'Only the roof';
    const wrapLine =
        'Rain on the roof and all along the lane until the light went';
    Story picnic(String body) => readCardStory('s', 1996, 'Picnic', body: body);
    await tester.pumpWidget(
      MaterialApp(
        theme: albumTheme(),
        home: Scaffold(
          body: CompactCard(
            story: picnic(shortLine),
            ink: albumInk,
            columnWidth: 480,
          ),
        ),
      ),
    );
    final oneLine = tester
        .getSize(find.byKey(const Key('compact-quote')))
        .height;
    await tester.pumpWidget(
      MaterialApp(
        theme: albumTheme(),
        home: Scaffold(
          body: CompactCard(
            story: picnic(wrapLine),
            ink: albumInk,
            columnWidth: 480,
          ),
        ),
      ),
    );
    final wrapped = tester.widget<Text>(find.text(wrapLine));
    expect(wrapped.maxLines, 2);
    final twoLine = tester
        .getSize(find.byKey(const Key('compact-quote')))
        .height;
    expect(oneLine, closeTo(twoLine, 1));
  });

  testWidgets('no photo renders quote card with first line', (tester) async {
    await tester.pumpWidget(
      readCardHost(
        readCardStory(
          's',
          1996,
          'Picnic',
          body: 'Rain on the roof\nThen quiet',
        ),
      ),
    );

    expect(find.byKey(const Key('quote-card')), findsOneWidget);
    expect(find.text('Rain on the roof'), findsOneWidget);
    expect(find.text('“'), findsOneWidget);
    final art = tester.getSize(find.byType(AspectRatio));
    final quote = tester.getSize(find.byKey(const Key('quote-card')));
    expect(quote.width, closeTo(art.width, 1));
    expect(quote.height, closeTo(art.height, 1));
    final mark = tester.widget<Text>(find.text('“'));
    expect(mark.style?.fontSize, 48);
    expect(mark.style?.color, albumTerracotta);
    final line = tester.widget<Text>(find.text('Rain on the roof'));
    expect(line.maxLines, 2);
    expect(line.overflow, TextOverflow.ellipsis);
    expect(line.style?.fontSize, 14);
    expect(line.style?.fontStyle, FontStyle.italic);
    expect(line.style?.color, albumInk);
  });

  testWidgets('single-line body not repeated under quote', (tester) async {
    await tester.pumpWidget(
      readCardHost(
        readCardStory('s', 1996, 'Picnic', body: 'Only the roof'),
        showBody: true,
      ),
    );

    expect(find.text('Only the roof'), findsOneWidget);
  });

  testWidgets('multi-line body keeps lines after the quote', (tester) async {
    await tester.pumpWidget(
      readCardHost(
        readCardStory(
          's',
          1996,
          'Picnic',
          body: 'Rain on the roof\nThen quiet\nAnd more',
        ),
        showBody: true,
        height: 900,
      ),
    );

    expect(find.text('Rain on the roof'), findsOneWidget);
    final excerpt = tester.widget<Text>(
      find.text('Rain on the roof\nThen quiet\nAnd more'),
    );
    expect(excerpt.maxLines, 3);
    expect(excerpt.overflow, TextOverflow.ellipsis);
  });

  testWidgets('loaded cover keeps the full body', (tester) async {
    final photos = ReadCardTestPhotos();
    await tester.pumpWidget(
      readCardHost(
        readCardStory(
          's',
          1996,
          'Picnic',
          body: 'Rain on the roof\nThen quiet',
          paths: const ['ok.jpg'],
        ),
        photos: () => photos,
        cache: ThreadPhotoCache(),
        showBody: true,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(Image), findsOneWidget);
    expect(find.byKey(const Key('quote-card')), findsNothing);
    expect(find.text('Rain on the roof\nThen quiet'), findsOneWidget);
  });

  testWidgets('failed cover shows its line once when the body is open', (
    tester,
  ) async {
    final photos = ReadCardTestPhotos(fail: {'gone.jpg'});
    await tester.pumpWidget(
      readCardHost(
        readCardStory(
          's',
          1996,
          'Picnic',
          body: 'The first line',
          paths: const ['gone.jpg'],
        ),
        photos: () => photos,
        cache: ThreadPhotoCache(),
        showBody: true,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('quote-card')), findsOneWidget);
    expect(find.text('The first line'), findsOneWidget);
  });

  testWidgets('failed cover stays one line when the story is replaced', (
    tester,
  ) async {
    final photos = ReadCardTestPhotos(fail: {'gone.jpg'});
    final cache = ThreadPhotoCache();
    await tester.pumpWidget(
      readCardHost(
        readCardStory(
          's',
          1996,
          'Picnic',
          body: 'The first line',
          paths: const ['gone.jpg'],
        ),
        photos: () => photos,
        cache: cache,
        showBody: true,
      ),
    );
    await tester.pumpAndSettle();

    await tester.pumpWidget(
      readCardHost(
        readCardStory(
          's',
          1996,
          'Supper',
          body: 'The first line',
          paths: const ['gone.jpg'],
        ),
        photos: () => photos,
        cache: cache,
        showBody: true,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Supper'), findsOneWidget);
    expect(find.byKey(const Key('quote-card')), findsOneWidget);
    expect(find.text('The first line'), findsOneWidget);
  });

  testWidgets('browse shows the lead photo only when there are two', (
    tester,
  ) async {
    final photos = ReadCardTestPhotos();
    await tester.pumpWidget(
      readCardHost(
        readCardStory('s', 1996, 'Picnic', paths: const ['a.jpg', 'b.jpg']),
        photos: () => photos,
        cache: ThreadPhotoCache(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(PhotoFan), findsNothing);
    expect(find.byType(PhotoCover), findsOneWidget);
    expect(find.byType(Image), findsOneWidget);
    expect(find.byKey(const Key('quote-card')), findsNothing);
  });

  testWidgets('photos with a null gateway or cache render the quote card', (
    tester,
  ) async {
    final story = readCardStory(
      's',
      1996,
      'Picnic',
      body: 'Kept',
      paths: const ['a.jpg'],
    );

    await tester.pumpWidget(
      readCardHost(story, photos: () => ReadCardTestPhotos()),
    );
    expect(find.byKey(const Key('quote-card')), findsOneWidget);
    expect(find.byType(PhotoFan), findsNothing);
    expect(find.byType(PhotoCover), findsNothing);

    await tester.pumpWidget(readCardHost(story, cache: ThreadPhotoCache()));
    expect(find.byKey(const Key('quote-card')), findsOneWidget);
    expect(find.byType(PhotoFan), findsNothing);
    expect(find.byType(PhotoCover), findsNothing);
  });

  testWidgets('failed photo falls back to quote card', (tester) async {
    final photos = ReadCardTestPhotos(fail: {'gone.jpg'});
    await tester.pumpWidget(
      readCardHost(
        readCardStory(
          's',
          1996,
          'Picnic',
          body: 'The first line',
          paths: const ['gone.jpg'],
        ),
        photos: () => photos,
        cache: ThreadPhotoCache(),
      ),
    );
    await tester.pumpAndSettle();

    expect(photos.calls, ['gone.jpg']);
    expect(find.byType(Image), findsNothing);
    expect(find.byKey(const Key('quote-card')), findsOneWidget);
    expect(find.text('The first line'), findsOneWidget);
  });

  testWidgets('beat label includes 3 photos and 1 photo', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: albumTheme(),
        home: Column(
          children: [
            _tile(
              readCardStory(
                'a',
                1996,
                'Ada',
                paths: const ['a.jpg', 'b.jpg', 'c.jpg'],
              ),
            ),
            _tile(readCardStory('b', 1997, 'Bea', paths: const ['bea.jpg'])),
          ],
        ),
      ),
    );

    expect(find.bySemanticsLabel('1996, Ada, 3 photos'), findsOneWidget);
    expect(find.bySemanticsLabel('1997, Bea, 1 photo'), findsOneWidget);
  });

  test('photo version is the edit version at that index, else 0', () {
    final story = readCardStory(
      's',
      1996,
      'Picnic',
      paths: const ['a.jpg', 'b.jpg'],
      versions: const [4, 9],
    );

    expect(threadPhotoVersion(story, 0), 4);
    expect(threadPhotoVersion(story, 1), 9);
    expect(threadPhotoVersion(story, 2), 0);
  });

  testWidgets('fan is 400 by 300 at 1280 Read', (tester) async {
    await _pumpExpandedFan(tester, count: 5, areaHeight: 900, cardWidth: 560);
    _expectPrintSize(tester, 400, 300);
  });

  testWidgets('fan is 222 wide at 390', (tester) async {
    await _pumpExpandedFan(
      tester,
      count: 5,
      areaHeight: 600,
      cardWidth: 302,
      singleSide: true,
    );
    _expectPrintSize(tester, 222, 166.5);
  });

  testWidgets(
    'fan width is capped at 45 percent of area height times 4 over 3',
    (tester) async {
      await _pumpExpandedFan(tester, count: 3, areaHeight: 400, cardWidth: 560);
      _expectPrintSize(tester, 240, 180);
    },
  );

  testWidgets('fan width floors at 200 when content allows', (tester) async {
    await _pumpExpandedFan(tester, count: 3, areaHeight: 200, cardWidth: 560);
    _expectPrintSize(tester, 200, 150);
  });

  testWidgets('fan box fits 320 wide content without overflow', (tester) async {
    const content = 320.0;
    await _pumpExpandedFan(
      tester,
      count: 5,
      areaHeight: 900,
      cardWidth: content + threadExpandedPad * 2,
    );
    expect(tester.takeException(), isNull);
    final fan = tester.getRect(find.byType(PhotoFan));
    final art = tester.getRect(find.byKey(const Key('expanded-photo')));
    expect(fan.width, closeTo(content, 0.5));
    expect(fan.left, greaterThanOrEqualTo(art.left - 0.5));
    expect(fan.right, lessThanOrEqualTo(art.right + 0.5));
    _expectPrintSize(tester, 272, 204);
  });

  testWidgets('fan box fits 240 wide content without overflow', (tester) async {
    const content = 240.0;
    await _pumpExpandedFan(
      tester,
      count: 3,
      areaHeight: 900,
      cardWidth: content + threadExpandedPad * 2,
    );
    expect(tester.takeException(), isNull);
    final fan = tester.getRect(find.byType(PhotoFan));
    expect(fan.width, closeTo(content, 0.5));
    _expectPrintSize(tester, 192, 144);
  });

  testWidgets('fan width ignores an unknown area height', (tester) async {
    await _pumpExpandedFan(tester, count: 3, areaHeight: 0, cardWidth: 560);
    _expectPrintSize(tester, 400, 300);
  });

  testWidgets('three prints are the same size', (tester) async {
    await _pumpExpandedFan(tester, count: 5, areaHeight: 900, cardWidth: 560);
    final prints = _prints(tester);
    expect(prints, hasLength(3));
    for (final print in prints) {
      expect(print.rect.width, closeTo(400, 0.5));
      expect(print.rect.height, closeTo(300, 0.5));
    }
  });

  testWidgets('back prints are rotated minus 6 and plus 5 degrees', (
    tester,
  ) async {
    await _pumpExpandedFan(tester, count: 5, areaHeight: 900, cardWidth: 560);
    final degrees = [for (final print in _prints(tester)) _degrees(print.turns)]
      ..sort();
    expect(degrees, hasLength(3));
    expect(degrees[0], closeTo(-6, 0.05));
    expect(degrees[1], closeTo(0, 0.05));
    expect(degrees[2], closeTo(5, 0.05));
  });

  testWidgets('back prints offset 16 and 8 at W 400', (tester) async {
    await _pumpExpandedFan(tester, count: 5, areaHeight: 900, cardWidth: 560);
    _expectOffsets(tester, 16, 8);
  });

  testWidgets('back prints show at least 8 on two edges', (tester) async {
    await _pumpExpandedFan(tester, count: 5, areaHeight: 900, cardWidth: 560);
    _expectBackPrintVisibleEdges(tester, minGap: 8);
  });

  testWidgets('offset floors are 12 and 6', (tester) async {
    await _pumpExpandedFan(
      tester,
      count: 5,
      areaHeight: 600,
      cardWidth: 302,
      singleSide: true,
    );
    _expectOffsets(tester, 12, 6);
    await _pumpExpandedFan(tester, count: 3, areaHeight: 200, cardWidth: 560);
    _expectOffsets(tester, 12, 6);
  });

  testWidgets('mats are 6', (tester) async {
    await _pumpExpandedFan(tester, count: 2, areaHeight: 900, cardWidth: 560);
    final photo = find.byType(ThreadPhoto).first;
    final padding = tester
        .element(photo)
        .findAncestorWidgetOfExactType<Padding>()!;
    expect(padding.padding, const EdgeInsets.all(6));
    final box = tester
        .element(photo)
        .findAncestorWidgetOfExactType<DecoratedBox>()!;
    final decoration = box.decoration as BoxDecoration;
    expect(decoration.color, albumParchment);
    expect(decoration.border, Border.all(color: albumPillBorder));
    expect(decoration.boxShadow, isNull);
  });

  testWidgets('fan box is W plus 48 wide and three quarters W plus 48 tall', (
    tester,
  ) async {
    await _pumpExpandedFan(tester, count: 5, areaHeight: 900, cardWidth: 560);
    final fan = tester.getRect(find.byType(PhotoFan));
    expect(fan.width, closeTo(448, 0.5));
    expect(fan.height, closeTo(348, 0.5));
    final art = tester.getRect(find.byKey(const Key('expanded-photo')));
    expect(fan.center.dx, closeTo(art.center.dx, 0.5));
    expect(
      find.ancestor(
        of: find.byType(ThreadPhoto).first,
        matching: find.byType(ClipRect),
      ),
      findsNothing,
    );
  });

  testWidgets('+2 chip is text only', (tester) async {
    await _pumpExpandedFan(tester, count: 5, areaHeight: 900, cardWidth: 560);
    _expectChipInset(tester);
  });

  testWidgets('text scale 2 at 390 keeps the fan size and +2 on one line', (
    tester,
  ) async {
    await _pumpExpandedFan(
      tester,
      count: 5,
      areaHeight: 600,
      cardWidth: 302,
      singleSide: true,
      textScale: 2,
    );
    _expectPrintSize(tester, 222, 166.5);
    final fan = tester.getRect(find.byType(PhotoFan));
    expect(fan.width, closeTo(270, 0.5));
    expect(fan.height, closeTo(214.5, 0.5));
    expect(tester.getSize(find.text('+2')).height, lessThan(40));
    final chip = tester.getRect(find.byKey(const Key('photo-fan-chip')));
    expect(chip.left, greaterThanOrEqualTo(fan.left - 0.5));
    expect(chip.right, lessThanOrEqualTo(fan.right + 0.5));
    expect(chip.top, greaterThanOrEqualTo(fan.top - 0.5));
    expect(chip.bottom, lessThanOrEqualTo(fan.bottom + 0.5));
  });

  testWidgets('decode width is displayed width times device pixel ratio', (
    tester,
  ) async {
    await _expectDecodeAt(tester, 1);
    await _expectDecodeAt(tester, 3);
  });
}

Future<void> _pumpFan(WidgetTester tester, int count) async {
  final photos = ReadCardTestPhotos();
  await tester.pumpWidget(
    MaterialApp(
      theme: albumTheme(),
      home: Scaffold(
        body: Center(
          child: PhotoFan(
            width: 400,
            story: readCardStory(
              's',
              1996,
              'Picnic',
              paths: [for (var i = 0; i < count; i++) 'p/$i.jpg'],
            ),
            photos: () => photos,
            cache: ThreadPhotoCache(),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _pumpExpandedFan(
  WidgetTester tester, {
  required int count,
  required double areaHeight,
  required double cardWidth,
  bool singleSide = false,
  double textScale = 1,
}) async {
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.binding.setSurfaceSize(const Size(1280, 1600));
  await tester.pumpWidget(
    MaterialApp(
      theme: albumTheme(),
      builder: (context, child) {
        return MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        );
      },
      home: ExpandedCard(
        story: readCardStory(
          's',
          1996,
          'Picnic',
          paths: [for (var i = 0; i < count; i++) 'p/$i.jpg'],
        ),
        ink: albumInk,
        width: cardWidth,
        singleSide: singleSide,
        areaHeight: areaHeight,
        semanticsLabel: 'card',
        photos: ReadCardTestPhotos.new,
        cache: ThreadPhotoCache(),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

typedef _Print = ({Rect rect, double turns});

List<_Print> _prints(WidgetTester tester) {
  final photos = find.byType(ThreadPhoto);
  return [
    for (var i = 0; i < photos.evaluate().length; i++)
      _printOf(tester, photos.at(i)),
  ];
}

_Print _printOf(WidgetTester tester, Finder photo) {
  final transform = tester
      .element(photo)
      .findAncestorWidgetOfExactType<Transform>()!;
  final matrix = transform.transform;
  return (
    rect: tester.getRect(find.byWidget(transform)),
    turns: math.atan2(matrix.entry(1, 0), matrix.entry(0, 0)),
  );
}

double _degrees(double turns) => turns * 180 / math.pi;

void _expectPrintSize(WidgetTester tester, double width, double height) {
  final prints = _prints(tester);
  expect(prints, isNotEmpty);
  for (final print in prints) {
    expect(print.rect.width, closeTo(width, 0.5));
    expect(print.rect.height, closeTo(height, 0.5));
  }
}

void _expectBackPrintVisibleEdges(
  WidgetTester tester, {
  required double minGap,
}) {
  final prints = _prints(tester);
  final front = prints.firstWhere((item) => item.turns.abs() < 0.001).rect;
  for (final print in prints) {
    if (print.turns.abs() < 0.001) continue;
    final back = print.rect;
    var showing = 0;
    if (front.left - back.left >= minGap) showing++;
    if (front.top - back.top >= minGap) showing++;
    if (back.right - front.right >= minGap) showing++;
    if (back.bottom - front.bottom >= minGap) showing++;
    expect(showing, greaterThanOrEqualTo(2));
  }
}

void _expectOffsets(WidgetTester tester, double sideways, double up) {
  final prints = _prints(tester);
  for (final print in prints) {
    if (print.turns.abs() < 0.001) continue;
    final front = prints.firstWhere((item) => item.turns.abs() < 0.001);
    final dx = print.rect.left - front.rect.left;
    final dy = front.rect.top - print.rect.top;
    expect(dy, closeTo(up, 0.5));
    if (print.turns < 0) {
      expect(dx, closeTo(-sideways, 0.5));
    } else {
      expect(dx, closeTo(sideways, 0.5));
    }
  }
}

Rect _frontPhotoRect(WidgetTester tester) {
  final frontPhoto = find
      .descendant(of: find.byType(PhotoFan), matching: find.byType(ThreadPhoto))
      .last;
  return tester.getRect(frontPhoto);
}

void _expectChipInset(WidgetTester tester) {
  final photo = _frontPhotoRect(tester);
  final chip = tester.getRect(find.byKey(const Key('photo-fan-chip')));
  expect(photo.right - chip.right, closeTo(8, 0.5));
  expect(photo.bottom - chip.bottom, closeTo(8, 0.5));
  expect(find.text('+2'), findsOneWidget);
  expect(find.text('photos'), findsNothing);
  expect(
    find.descendant(of: find.byType(PhotoFan), matching: find.byType(Icon)),
    findsNothing,
  );
  final style = tester.widget<Text>(find.text('+2')).style!;
  expect(style.fontSize, 13);
  expect(style.fontWeight, FontWeight.w600);
  expect(style.color, albumInk);
  final decoration =
      tester
              .widget<DecoratedBox>(find.byKey(const Key('photo-fan-chip')))
              .decoration
          as BoxDecoration;
  expect(decoration.color, albumParchment);
  expect(decoration.borderRadius, BorderRadius.circular(8));
}

Future<void> _expectDecodeAt(WidgetTester tester, double dpr) async {
  tester.view.devicePixelRatio = dpr;
  addTearDown(tester.view.resetDevicePixelRatio);
  await _pumpExpandedFan(tester, count: 5, areaHeight: 900, cardWidth: 560);
  _expectCacheMatchesDisplay(tester);
  await _pumpCover(tester, 360);
  _expectCacheMatchesDisplay(tester);
  await _pumpStrip(tester, 320);
  _expectCacheMatchesDisplay(tester);
  await _pumpExpandedFan(tester, count: 1, areaHeight: 400, cardWidth: 560);
  _expectCacheMatchesDisplay(tester);
}

void _expectCacheMatchesDisplay(WidgetTester tester) {
  final dpr = tester.view.devicePixelRatio;
  final images = find.byType(Image);
  expect(images, findsWidgets);
  final count = images.evaluate().length;
  for (var i = 0; i < count; i++) {
    final shown = tester.getSize(images.at(i)).width;
    final provider = tester.widget<Image>(images.at(i)).image;
    expect(provider, isA<ResizeImage>());
    expect((provider as ResizeImage).width, (shown * dpr).round());
  }
}

Future<void> _pumpCover(WidgetTester tester, double width) async {
  await tester.pumpWidget(
    readCardHost(
      readCardStory('s', 1996, 'Picnic', paths: const ['picnic.jpg']),
      columnWidth: width,
      height: 800,
      photos: ReadCardTestPhotos.new,
      cache: ThreadPhotoCache(),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _pumpStrip(WidgetTester tester, double width) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: albumTheme(),
      home: SizedBox(
        width: width,
        child: CompactCard(
          story: readCardStory('s', 1996, 'Picnic', paths: const ['a.jpg']),
          ink: albumInk,
          columnWidth: width,
          photos: ReadCardTestPhotos.new,
          cache: ThreadPhotoCache(),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _expectReadQuoteAboveDate(
  WidgetTester tester, {
  required int distance,
  required bool phone,
}) async {
  final width = phone ? 302.0 : 400.0;
  await tester.pumpWidget(
    MaterialApp(
      theme: albumTheme(),
      home: Scaffold(
        body: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: width,
            child: ThreadBeatTile(
              beat: StoryBeat(
                story: readCardStory(
                  's',
                  1984,
                  'Harvest',
                  body: 'We saved the loft for the last light',
                ),
              ),
              columnWidth: width,
              phone: phone,
              focusStoryId: 's',
              distance: distance,
            ),
          ),
        ),
      ),
    ),
  );

  final quote = tester.getRect(
    find.byKey(Key(distance == 0 ? 'quote-card' : 'compact-quote')),
  );
  final date = tester.getRect(find.text('1984'));
  expect(quote.bottom, lessThanOrEqualTo(date.top));
}

Widget _browseSemantics(
  Story story,
  String label, {
  PhotosGateway Function()? photos,
}) {
  return MaterialApp(
    theme: albumTheme(),
    home: Scaffold(
      body: Align(
        alignment: Alignment.topCenter,
        child: StoryCard(
          story: story,
          columnWidth: 360,
          ink: albumInk,
          semanticsLabel: label,
          onOpen: () {},
          photos: photos,
          cache: photos == null ? null : ThreadPhotoCache(),
        ),
      ),
    ),
  );
}

void _expectOneBeatLabel(WidgetTester tester, String label) {
  final root = tester.getSemantics(find.byType(StoryCard));
  final labels = <String>[];
  bool walk(SemanticsNode node) {
    if (node.label.isNotEmpty) labels.add(node.label);
    node.visitChildren(walk);
    return true;
  }

  walk(root);
  expect(labels, [label, 'Open story']);
}

Widget _tile(Story story) {
  return ThreadBeatTile(
    beat: StoryBeat(story: story),
    columnWidth: 200,
    focusStoryId: 'other',
    distance: 1,
  );
}
