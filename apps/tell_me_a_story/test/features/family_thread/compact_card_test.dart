import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:tell_me_a_story/core/theme/album_theme.dart';
import 'package:tell_me_a_story/data/family_thread_density.dart';
import 'package:tell_me_a_story/data/photos_api.dart';
import 'package:tell_me_a_story/data/stories_api.dart';
import 'package:tell_me_a_story/features/family_thread/card_chips.dart';
import 'package:tell_me_a_story/features/family_thread/compact_card.dart';
import 'package:tell_me_a_story/features/family_thread/photo_fan.dart';
import 'package:tell_me_a_story/features/family_thread/thread_beat.dart';
import 'package:tell_me_a_story/features/family_thread/thread_beat_tile.dart';
import 'package:tell_me_a_story/features/family_thread/thread_photo_cache.dart';
import 'package:tell_me_a_story/features/family_thread/thread_view.dart';
import 'package:tell_me_a_story/features/family_thread/year_medallion.dart';

import 'read_card_test_support.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  testWidgets(
    'a photo compact card is a 2:1 strip with date, title, one chip row and a photo count',
    (tester) async {
      final photos = ReadCardTestPhotos();
      await tester.pumpWidget(
        _tile(
          readCardStory(
            'picnic',
            1996,
            'Picnic on the hill',
            paths: const ['a.jpg', 'b.jpg'],
            people: const [
              'Alexandria',
              'Christopher',
              'Montgomery',
              'Josephine',
              'Bartholomew',
              'Guadalupe',
            ],
          ),
          photos: () => photos,
          cache: ThreadPhotoCache(),
          onOpen: () {},
        ),
      );
      await tester.pumpAndSettle();

      final card = tester.getRect(_parchment);
      final strip = tester.getRect(find.byType(AspectRatio));
      expect(
        tester.widget<AspectRatio>(find.byType(AspectRatio)).aspectRatio,
        2,
      );
      expect(strip.width, closeTo(card.width, 1));
      expect(strip.height, closeTo(strip.width / 2, 1));
      expect(strip.top, closeTo(card.top, 1));
      expect(find.byType(Image), findsOneWidget);
      expect(find.byType(PhotoFan), findsNothing);
      expect(find.byType(YearMedallion), findsNothing);

      final date = tester.widget<Text>(find.text('1996'));
      expect(date.style?.fontSize, 12);
      expect(date.style?.color, albumInkDim);
      expect(
        strip.bottom,
        lessThanOrEqualTo(tester.getRect(find.text('1996')).top),
      );

      final title = tester.widget<Text>(find.text('Picnic on the hill'));
      expect(title.maxLines, 2);
      expect(title.overflow, TextOverflow.ellipsis);
      expect(title.style?.fontSize, 20);
      expect(title.style?.fontWeight, FontWeight.w400);
      expect(title.style?.fontFamily, contains('Newsreader'));
      expect(title.style?.color, albumInk);

      expect(tester.getSize(find.byType(CardChips)).height, closeTo(28, 2));
      expect(find.textContaining(RegExp(r'^\+\d+$')), findsOneWidget);
      expect(find.text('Guadalupe'), findsNothing);
      expect(find.text('2 photos'), findsOneWidget);
      expect(
        tester.getRect(find.text('2 photos')).top,
        greaterThan(tester.getRect(find.text('Picnic on the hill')).bottom),
      );
      expect(find.text('Open story'), findsNothing);

      final box = tester.widget<Container>(_parchment);
      final fill = box.decoration! as BoxDecoration;
      final edge = box.foregroundDecoration! as BoxDecoration;
      expect(fill.color, albumParchment);
      expect(fill.borderRadius, BorderRadius.circular(12));
      expect(edge.border, isA<Border>());
      final border = edge.border! as Border;
      expect(border.top.color, albumPillBorder);
      expect(border.top.width, 1);
    },
  );

  testWidgets('a no-photo story with a body shows the compact quote', (
    tester,
  ) async {
    await tester.pumpWidget(
      _tile(readCardStory('loft', 1984, 'Harvest', body: 'We saved the loft')),
    );

    expect(find.byKey(const Key('compact-quote')), findsOneWidget);
    final placeholder = find.descendant(
      of: find.byKey(const Key('compact-quote')),
      matching: find.byWidgetPredicate((widget) {
        if (widget is! Visibility) return false;
        final child = widget.child;
        return child is Text && child.data == 'A\nA';
      }),
    );
    expect(tester.widget<Visibility>(placeholder).visible, isFalse);
    expect(find.text('We saved the loft'), findsOneWidget);
    expect(find.byType(AspectRatio), findsNothing);
    final quote = tester.getRect(find.byKey(const Key('compact-quote')));
    final date = tester.getRect(find.text('1984'));
    expect(quote.bottom, lessThanOrEqualTo(date.top));
  });

  testWidgets('a no-photo story with an empty body shows no quote mark', (
    tester,
  ) async {
    await tester.pumpWidget(_tile(readCardStory('bare', 1972, 'Bare')));

    expect(find.byKey(const Key('compact-quote')), findsNothing);
    expect(find.text('“'), findsNothing);
    expect(find.text('Bare'), findsOneWidget);
    expect(find.text('1972'), findsOneWidget);
    final date = tester.getRect(find.text('1972'));
    final card = tester.getRect(_parchment);
    expect(date.top, closeTo(card.top + 16, 1));
  });

  testWidgets('tapping an unfocused read card asks to focus it', (
    tester,
  ) async {
    bool? tookFocus;
    await tester.pumpWidget(
      _tile(
        readCardStory('barn', 1990, 'Barn'),
        onBeat: ({required bool focused}) => tookFocus = focused,
      ),
    );

    await tester.tap(find.text('Barn'));
    expect(tookFocus, isFalse);
  });

  testWidgets('distance fade covers the photo and leaves the title solid', (
    tester,
  ) async {
    final photos = ReadCardTestPhotos();
    await tester.pumpWidget(
      _tile(
        readCardStory('picnic', 1996, 'Picnic', paths: const ['a.jpg']),
        photos: () => photos,
        cache: ThreadPhotoCache(),
        distance: 2,
      ),
    );
    await tester.pumpAndSettle();

    expect(_opacity(tester, find.byType(Image)), 0.3);
    expect(_opacity(tester, find.text('Picnic')), 1);
    expect(tester.widget<Text>(find.text('Picnic')).style?.color, albumInkDim);

    await tester.pumpWidget(
      _tile(
        readCardStory('picnic', 1996, 'Picnic', paths: const ['a.jpg']),
        photos: () => photos,
        cache: ThreadPhotoCache(),
        distance: 1,
      ),
    );
    await tester.pumpAndSettle();
    expect(_opacity(tester, find.byType(Image)), 0.6);
    expect(_opacity(tester, find.text('Picnic')), 1);
    expect(tester.widget<Text>(find.text('Picnic')).style?.color, albumInk);

    await tester.pumpWidget(
      _tile(
        readCardStory('picnic', 1996, 'Picnic', paths: const ['a.jpg']),
        photos: () => photos,
        cache: ThreadPhotoCache(),
        distance: 2,
        reducedMotion: true,
      ),
    );
    await tester.pumpAndSettle();
    expect(_opacity(tester, find.byType(Image)), 1);
  });

  testWidgets(
    'compact cards are about 400 wide at 1280 and fill the phone column',
    (tester) async {
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.binding.setSurfaceSize(const Size(1280, 900));
      await tester.pumpWidget(_thread(width: 1280));
      await tester.pumpAndSettle();
      expect(
        tester
            .getSize(
              find.descendant(
                of: find.byKey(const ValueKey('older')),
                matching: find.byType(CompactCard),
              ),
            )
            .width,
        closeTo(400, 1),
      );

      await tester.binding.setSurfaceSize(const Size(390, 844));
      await tester.pumpWidget(_thread(width: 390));
      await tester.pumpAndSettle();
      expect(
        tester
            .getSize(
              find.descendant(
                of: find.byKey(const ValueKey('older')),
                matching: find.byType(CompactCard),
              ),
            )
            .width,
        closeTo(302, 1),
      );
    },
  );
}

double _opacity(WidgetTester tester, Finder target) {
  final fade = find
      .ancestor(of: target, matching: find.byType(FadeTransition))
      .first;
  return tester.widget<FadeTransition>(fade).opacity.value;
}

Finder get _parchment => _parchmentOf(null);

Finder _parchmentOf(String? storyId) {
  final card = find.byWidgetPredicate((widget) {
    if (widget is! Container) return false;
    final decoration = widget.decoration;
    return decoration is BoxDecoration && decoration.color == albumParchment;
  });
  if (storyId == null) return card;
  return find.descendant(of: find.byKey(ValueKey(storyId)), matching: card);
}

Widget _thread({required double width}) {
  return MaterialApp(
    theme: albumTheme(),
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(size: Size(width, 900)),
      child: child!,
    ),
    home: Scaffold(
      body: SizedBox(
        width: width,
        height: 900,
        child: ThreadView(
          stories: [
            readCardStory('older', 1984, 'Older'),
            readCardStory('newer', 1996, 'Newer'),
          ],
          focusStoryId: 'newer',
          density: FamilyThreadDensity.read,
        ),
      ),
    ),
  );
}

Widget _tile(
  Story story, {
  double columnWidth = 400,
  int distance = 1,
  PhotosGateway Function()? photos,
  ThreadPhotoCache? cache,
  void Function({required bool focused})? onBeat,
  VoidCallback? onOpen,
  bool reducedMotion = false,
}) {
  return MaterialApp(
    theme: albumTheme(),
    builder: (context, child) {
      return MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: reducedMotion),
        child: child!,
      );
    },
    home: Scaffold(
      body: Align(
        alignment: Alignment.topLeft,
        child: SizedBox(
          width: columnWidth,
          child: ThreadBeatTile(
            beat: StoryBeat(story: story),
            columnWidth: columnWidth,
            focusStoryId: 'other',
            distance: distance,
            photos: photos,
            cache: cache,
            onBeat: onBeat,
            onOpen: onOpen,
          ),
        ),
      ),
    ),
  );
}
