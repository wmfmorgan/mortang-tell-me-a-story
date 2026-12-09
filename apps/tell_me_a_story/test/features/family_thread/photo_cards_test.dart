import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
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

import '../../support/quiet_gateways.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  testWidgets('one photo renders a 4:3 cover', (tester) async {
    final photos = _Photos();
    await tester.pumpWidget(
      _card(
        _story('s', 1996, 'Picnic', paths: const ['picnic.jpg']),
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
  });

  testWidgets('five photos render three prints and +2', (tester) async {
    await _pumpFan(tester, 5);

    expect(find.byType(Image), findsNWidgets(3));
    expect(find.text('+2'), findsOneWidget);
    expect(tester.widget<Text>(find.text('+2')).style?.fontSize, 13);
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
          _story(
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
          _story('p', 1972, 'Picnic', paths: const ['picnic.jpg']),
          '1972, Picnic, 1 photo',
          photos: _Photos.new,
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
        _card(
          _story(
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
    await tester.pumpWidget(_card(_story('s', 1996, 'Picnic'), showBody: true));
    expect(find.byKey(const Key('compact-quote')), findsNothing);
    expect(find.text('Picnic'), findsOneWidget);
    expect(find.text('1996'), findsOneWidget);

    await tester.pumpWidget(
      MaterialApp(
        theme: albumTheme(),
        home: Scaffold(
          body: ThreadBeatTile(
            beat: StoryBeat(story: _story('s', 1984, 'Harvest')),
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
      _card(_story('s', 1996, 'Picnic', body: 'Only the roof'), showBody: true),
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
    Story picnic(String body) => _story('s', 1996, 'Picnic', body: body);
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
      _card(_story('s', 1996, 'Picnic', body: 'Rain on the roof\nThen quiet')),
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
      _card(_story('s', 1996, 'Picnic', body: 'Only the roof'), showBody: true),
    );

    expect(find.text('Only the roof'), findsOneWidget);
  });

  testWidgets('multi-line body keeps lines after the quote', (tester) async {
    await tester.pumpWidget(
      _card(
        _story(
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
    final photos = _Photos();
    await tester.pumpWidget(
      _card(
        _story(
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
    final photos = _Photos(fail: {'gone.jpg'});
    await tester.pumpWidget(
      _card(
        _story(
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
    final photos = _Photos(fail: {'gone.jpg'});
    final cache = ThreadPhotoCache();
    await tester.pumpWidget(
      _card(
        _story(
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
      _card(
        _story(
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
    final photos = _Photos();
    await tester.pumpWidget(
      _card(
        _story('s', 1996, 'Picnic', paths: const ['a.jpg', 'b.jpg']),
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
    final story = _story(
      's',
      1996,
      'Picnic',
      body: 'Kept',
      paths: const ['a.jpg'],
    );

    await tester.pumpWidget(_card(story, photos: () => _Photos()));
    expect(find.byKey(const Key('quote-card')), findsOneWidget);
    expect(find.byType(PhotoFan), findsNothing);
    expect(find.byType(PhotoCover), findsNothing);

    await tester.pumpWidget(_card(story, cache: ThreadPhotoCache()));
    expect(find.byKey(const Key('quote-card')), findsOneWidget);
    expect(find.byType(PhotoFan), findsNothing);
    expect(find.byType(PhotoCover), findsNothing);
  });

  testWidgets('failed photo falls back to quote card', (tester) async {
    final photos = _Photos(fail: {'gone.jpg'});
    await tester.pumpWidget(
      _card(
        _story(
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
              _story(
                'a',
                1996,
                'Ada',
                paths: const ['a.jpg', 'b.jpg', 'c.jpg'],
              ),
            ),
            _tile(_story('b', 1997, 'Bea', paths: const ['bea.jpg'])),
          ],
        ),
      ),
    );

    expect(find.bySemanticsLabel('1996, Ada, 3 photos'), findsOneWidget);
    expect(find.bySemanticsLabel('1997, Bea, 1 photo'), findsOneWidget);
  });

  test('photo version is the edit version at that index, else 0', () {
    final story = _story(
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
}

Future<void> _pumpFan(WidgetTester tester, int count) async {
  final photos = _Photos();
  await tester.pumpWidget(
    MaterialApp(
      theme: albumTheme(),
      home: Scaffold(
        body: Center(
          child: PhotoFan(
            story: _story(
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
                story: _story(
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

Widget _card(
  Story story, {
  bool showBody = false,
  PhotosGateway Function()? photos,
  ThreadPhotoCache? cache,
  double height = 124,
}) {
  return MaterialApp(
    theme: albumTheme(),
    home: Scaffold(
      body: Align(
        alignment: Alignment.topLeft,
        child: SizedBox(
          height: height,
          width: 480,
          child: StoryCard(
            story: story,
            columnWidth: 480,
            ink: albumInk,
            semanticsLabel: 'card',
            showBody: showBody,
            photos: photos,
            cache: cache,
          ),
        ),
      ),
    ),
  );
}

Widget _tile(Story story) {
  return ThreadBeatTile(
    beat: StoryBeat(story: story),
    columnWidth: 200,
    focusStoryId: 'other',
    distance: 1,
  );
}

Story _story(
  String id,
  int year,
  String title, {
  String? body,
  List<String> paths = const [],
  List<int>? versions,
}) {
  return Story(
    id: id,
    familyId: 'family',
    authorId: 'author',
    status: StoryStatus.published,
    timeframeStart: DateTime.utc(year, 6, 1),
    datePrecision: StoryDatePrecision.year,
    title: title,
    body: body,
    photoPaths: paths,
    photoEditVersions: versions ?? [for (final _ in paths) 0],
  );
}

class _Photos extends QuietPhotos {
  _Photos({this.fail = const {}});

  final Set<String> fail;
  final calls = <String>[];

  @override
  Future<Uint8List> downloadBytes(String storagePath) async {
    calls.add(storagePath);
    if (fail.contains(storagePath)) {
      throw const StorageException('missing', statusCode: '404');
    }
    return _png;
  }
}

final _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAIAAACQd1PeAAAADElEQVR4nGP4z8AA'
  'AAMBAQDJ/pLvAAAAAElFTkSuQmCC',
);
