import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:tell_me_a_story/core/theme/album_header.dart';
import 'package:tell_me_a_story/core/theme/album_theme.dart';
import 'package:tell_me_a_story/data/families_api.dart';
import 'package:tell_me_a_story/data/family_selection.dart';
import 'package:tell_me_a_story/data/photos_api.dart';
import 'package:tell_me_a_story/data/stories_api.dart';
import 'package:tell_me_a_story/features/family_thread/family_thread_page.dart';
import 'package:tell_me_a_story/features/family_thread/hollow_dot.dart';
import 'package:tell_me_a_story/features/family_thread/photo_cover.dart';
import 'package:tell_me_a_story/features/family_thread/photo_fan.dart';
import 'package:tell_me_a_story/features/family_thread/stitch_ring.dart';
import 'package:tell_me_a_story/features/family_thread/story_card.dart';
import 'package:tell_me_a_story/features/family_thread/thread_beat.dart';
import 'package:tell_me_a_story/features/family_thread/thread_beat_tile.dart';
import 'package:tell_me_a_story/features/family_thread/thread_filter.dart';
import 'package:tell_me_a_story/features/family_thread/thread_keyboard.dart';
import 'package:tell_me_a_story/features/family_thread/thread_photo_cache.dart';
import 'package:tell_me_a_story/features/family_thread/year_medallion.dart';

import '../../support/family_thread_surface.dart';
import '../../support/quiet_gateways.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);
  tearDown(FamilySelection.clear);

  testWidgets('decade tap at overview opens browse', (tester) async {
    await tester.pumpWidget(_plain(_pair()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Overview'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('2000s · 1 story'));
    await tester.pumpAndSettle();

    expectOnFocusLine(tester, 'Newest');
    expect(find.text('2000s · 1 story'), findsNothing);
    expect(find.bySemanticsLabel('Showing Read'), findsNothing);
    expect(find.text('Kept the letter'), findsOneWidget);
  });

  testWidgets('unfocused year snaps and opens its card', (tester) async {
    _tall(tester);
    await tester.pumpWidget(_plain(_pair(barnBody: 'Barn letter')));
    await tester.pumpAndSettle();

    await tester.tap(find.text('1990'));
    await tester.pumpAndSettle();

    expectOnFocusLine(tester, 'Barn');
    expect(find.bySemanticsLabel('Showing Read'), findsNothing);
    expect(find.text('Barn letter'), findsOneWidget);
    expect(find.text('Open story'), findsOneWidget);
  });

  testWidgets('focused year drills to read', (tester) async {
    await tester.pumpWidget(_plain(_pair()));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('thread-year')));
    await tester.pumpAndSettle();

    expect(find.bySemanticsLabel('Showing Read'), findsOneWidget);
    expect(find.text('Kept the letter'), findsOneWidget);
    expectOnFocusLine(tester, 'Newest');
  });

  testWidgets('{k} more in {year} opens Read on the next story', (
    tester,
  ) async {
    _tall(tester);
    await tester.pumpWidget(_plain(_year()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('1996'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('2 more in 1996'));
    await tester.pumpAndSettle();

    expectOnFocusLine(tester, 'Second');
    expect(find.bySemanticsLabel('Showing Read'), findsOneWidget);
    expect(find.text('Second letter'), findsOneWidget);
  });

  testWidgets('card or Open story opens the reader', (tester) async {
    await tester.pumpWidget(_router(_pair()));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Newest'));
    await tester.pumpAndSettle();
    expect(find.text('new'), findsOneWidget);

    await tester.tap(find.byKey(const Key('reader-back')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Open story'));
    await tester.pumpAndSettle();
    expect(find.text('new'), findsOneWidget);
  });

  testWidgets('unfocused read card snaps and expands', (tester) async {
    await tester.pumpWidget(_plain(_pair(barnBody: 'Barn letter')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Read'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Barn'));
    await tester.pumpAndSettle();

    expectOnFocusLine(tester, 'Barn');
    expect(find.text('Barn letter'), findsOneWidget);
  });

  testWidgets('focused read card opens the reader', (tester) async {
    await tester.pumpWidget(_router(_pair()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Read'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Newest'));
    await tester.pumpAndSettle();

    expect(find.text('new'), findsOneWidget);
  });

  testWidgets('enter drills one level, not straight to the reader', (
    tester,
  ) async {
    await tester.pumpWidget(_plain(_pair()));
    await tester.pumpAndSettle();

    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();

    expect(find.bySemanticsLabel('Showing Read'), findsOneWidget);
    expect(find.text('Kept the letter'), findsOneWidget);
    expect(find.text('Open story'), findsOneWidget);
    expect(find.byKey(const Key('reader-back')), findsNothing);
  });

  testWidgets('back from reader keeps density focus and scroll', (
    tester,
  ) async {
    await tester.pumpWidget(_router(_span()));
    await tester.pumpAndSettle();
    await _key(tester, LogicalKeyboardKey.arrowUp);
    await _key(tester, LogicalKeyboardKey.arrowUp);
    await tester.tap(find.text('Read'));
    await tester.pumpAndSettle();
    final offset = _offset(tester);

    await tester.tap(find.text('Open story'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('reader-back')));
    await tester.pumpAndSettle();

    expect(find.text('mid'), findsNothing);
    expectOnFocusLine(tester, 'Mid');
    expect(
      find.descendant(
        of: find.byType(StoryCard),
        matching: find.text('Mid letter'),
      ),
      findsOneWidget,
    );
    expect(_offset(tester), closeTo(offset, 0.5));
  });

  testWidgets(
    'card button takes focus and Enter activates it, not drill-down',
    (tester) async {
      await tester.pumpWidget(_router(_pair()));
      await tester.pumpAndSettle();

      await _tab(tester);
      expect(_buttonFocused(tester), isTrue);
      _expectRing(tester);

      await _tab(tester, shift: true);
      expect(_threadFocused(tester), isTrue);

      await _tab(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();

      expect(find.text('new'), findsOneWidget);
      expect(find.bySemanticsLabel('Showing Read'), findsNothing);
    },
  );

  testWidgets('arrow keys do nothing while a card control has focus', (
    tester,
  ) async {
    await tester.pumpWidget(_plain(_pair()));
    await tester.pumpAndSettle();
    await _tab(tester);

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.pumpAndSettle();

    expect(_buttonFocused(tester), isTrue);
    expectOnFocusLine(tester, 'Newest');
  });

  testWidgets('End from Open story lands on the last beat and returns focus', (
    tester,
  ) async {
    await tester.pumpWidget(
      _plain([
        _story('old', 1980, 'Old'),
        _story('mid', 1996, 'Mid'),
        _story('new', 2004, 'Newest'),
      ]),
    );
    await tester.pumpAndSettle();
    await _key(tester, LogicalKeyboardKey.arrowUp);
    await _key(tester, LogicalKeyboardKey.arrowUp);
    expectOnFocusLine(tester, 'Old');
    await _tab(tester);
    expect(_buttonFocused(tester), isTrue);

    await tester.sendKeyEvent(LogicalKeyboardKey.end);
    await tester.pumpAndSettle();

    expectOnFocusLine(tester, 'Newest');
    expect(_threadFocused(tester), isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.pumpAndSettle();
    expectOnFocusLine(tester, 'Mid');
  });

  testWidgets('thread keys still fire when the thread has focus', (
    tester,
  ) async {
    await tester.pumpWidget(_plain(_pair()));
    await tester.pumpAndSettle();

    await _key(tester, LogicalKeyboardKey.arrowUp);
    expectOnFocusLine(tester, 'Barn');

    await tester.sendKeyEvent(LogicalKeyboardKey.equal);
    await tester.pump();
    expect(find.bySemanticsLabel('Showing Read'), findsOneWidget);
  });

  testWidgets('back restores focus to the thread node on the same story', (
    tester,
  ) async {
    await tester.pumpWidget(_router(_pair()));
    await tester.pumpAndSettle();
    await _tab(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('reader-back')));
    await tester.pumpAndSettle();

    expect(_threadFocused(tester), isTrue);
    expect(_buttonFocused(tester), isFalse);
    expectOnFocusLine(tester, 'Newest');
    expect(find.byType(StitchRing), findsOneWidget);
  });

  testWidgets('browse card is upright with the photo on top', (tester) async {
    final photos = _BytesPhotos();
    await _pumpCard(
      tester,
      _story('s', 1996, 'Picnic', paths: const ['picnic.jpg']),
      photos: () => photos,
      cache: ThreadPhotoCache(),
    );

    final photo = tester.getRect(find.byType(AspectRatio));
    final title = tester.getRect(find.text('Picnic'));
    expect(photo.bottom, lessThanOrEqualTo(title.top));
    expect(photo.width, greaterThan(photo.height));
  });

  testWidgets('card width clamps 280 to 360 and fills the single-side column', (
    tester,
  ) async {
    final story = _story('s', 1996, 'Picnic');
    await _pumpCard(tester, story, columnWidth: 800);
    expect(
      tester.getSize(find.byKey(const Key('browse-story-card'))).width,
      360,
    );

    await _pumpCard(tester, story, columnWidth: 100);
    expect(
      tester.getSize(find.byKey(const Key('browse-story-card'))).width,
      280,
    );

    await _pumpCard(tester, story, columnWidth: 302, phone: true);
    expect(
      tester.getSize(find.byKey(const Key('browse-story-card'))).width,
      302,
    );

    await _pumpCard(tester, story, columnWidth: 400, phone: true);
    expect(
      tester.getSize(find.byKey(const Key('browse-story-card'))).width,
      400,
    );
  });

  testWidgets('cover is card width by three quarters (360 by 270)', (
    tester,
  ) async {
    await _pumpCard(tester, _story('s', 1996, 'Picnic'), columnWidth: 360);

    final card = tester.getSize(find.byKey(const Key('browse-story-card')));
    final cover = tester.getSize(find.byType(AspectRatio));
    expect(card.width, 360);
    expect(cover.width, 360);
    expect(cover.height, 270);
  });

  testWidgets('lead photo only with 5 photos', (tester) async {
    final photos = _BytesPhotos();
    await _pumpCard(
      tester,
      _story(
        's',
        1996,
        'Picnic',
        paths: const ['a.jpg', 'b.jpg', 'c.jpg', 'd.jpg', 'e.jpg'],
      ),
      photos: () => photos,
      cache: ThreadPhotoCache(),
    );

    expect(find.byType(PhotoFan), findsNothing);
    expect(find.byType(PhotoCover), findsOneWidget);
    expect(find.byType(Image), findsOneWidget);
    expect(photos.calls, ['a.jpg']);
  });

  testWidgets('no photo fills the same 4:3 area with the quote', (
    tester,
  ) async {
    await _pumpCard(
      tester,
      _story('s', 1996, 'Picnic', body: 'Rain on the roof'),
      columnWidth: 360,
    );

    final cover = tester.getSize(find.byType(AspectRatio));
    expect(cover, const Size(360, 270));
    expect(find.byKey(const Key('quote-card')), findsOneWidget);
    expect(find.text('Rain on the roof'), findsOneWidget);
    expect(find.text('“'), findsOneWidget);
  });

  testWidgets(
    'title stops at 3 lines with ellipsis and the full title stays in semantics',
    (tester) async {
      final title = List.filled(30, 'Grandmother').join(' ');
      await _pumpCard(tester, _story('s', 1996, title), columnWidth: 360);

      final text = tester.widget<Text>(find.text(title));
      expect(text.maxLines, 3);
      expect(text.overflow, TextOverflow.ellipsis);
      expect(
        tester
            .renderObject<RenderParagraph>(find.text(title))
            .didExceedMaxLines,
        isTrue,
      );
      expect(find.bySemanticsLabel(title), findsOneWidget);
    },
  );

  testWidgets('footer reads 3 photos, 1 photo, or nothing', (tester) async {
    await _pumpCard(
      tester,
      _story('s', 1996, 'Picnic', paths: const ['a.jpg', 'b.jpg', 'c.jpg']),
    );
    expect(find.text('3 photos'), findsOneWidget);

    await _pumpCard(
      tester,
      _story('s', 1996, 'Picnic', paths: const ['a.jpg']),
    );
    expect(find.text('1 photo'), findsOneWidget);
    expect(find.text('1 photos'), findsNothing);

    await _pumpCard(tester, _story('s', 1996, 'Picnic'));
    expect(find.text('0 photos'), findsNothing);
    expect(find.textContaining(RegExp(r'\d+ photos?')), findsNothing);
  });

  testWidgets('Open story target is at least 44 by 44 and opens /stories/:id', (
    tester,
  ) async {
    await tester.pumpWidget(_router(_pair()));
    await tester.pumpAndSettle();

    final target = tester.getSize(find.byKey(const Key('open-story')));
    expect(target.width, greaterThanOrEqualTo(44));
    expect(target.height, greaterThanOrEqualTo(44));
    expect(find.byIcon(Icons.arrow_forward), findsOneWidget);

    await tester.tap(find.byKey(const Key('open-story')));
    await tester.pumpAndSettle();
    expect(find.text('new'), findsOneWidget);
  });

  testWidgets(
    'card height equals its computed height within 0.5 at 1.0 and 2.0 text scale',
    (tester) async {
      final story = _story(
        's',
        1996,
        'Picnic',
        people: const [(id: 'p', name: 'Ada')],
      );
      for (final scale in [1.0, 2.0]) {
        await _pumpCard(tester, story, columnWidth: 360, textScale: scale);
        final height = tester
            .getSize(find.byKey(const Key('browse-story-card')))
            .height;
        expect(height, closeTo(_browseHeight(scale), 0.5));
      }
    },
  );

  testWidgets(
    'browse unfocused row shows the medallion, year, and place · people',
    (tester) async {
      final story = _story(
        'barn',
        1990,
        'Barn',
        placeLabel: 'Farm',
        people: const [(id: 'p', name: 'Ada')],
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: albumTheme(),
          home: SizedBox(
            width: 400,
            child: ThreadBeatTile(
              beat: YearBeat(year: 1990, stories: [story]),
              focusStoryId: 'other',
              columnWidth: 400,
              distance: 1,
              bandOnLeft: false,
            ),
          ),
        ),
      );

      expect(find.text('1990'), findsOneWidget);
      expect(find.text('Farm · Ada'), findsOneWidget);
      expect(tester.getSize(find.byType(YearMedallion)), const Size(64, 64));
      final title = tester.widget<Text>(find.text('Barn'));
      expect(title.maxLines, 2);
      expect(title.style?.fontSize, 18);
      expect(title.style?.fontWeight, FontWeight.w400);
      expect(title.style?.color, albumInk);
      final medal = tester.getRect(find.byType(YearMedallion));
      final titleRect = tester.getRect(find.text('Barn'));
      expect(medal.left - titleRect.right, closeTo(12, 0.5));
    },
  );

  testWidgets('browse non-matching row is 44 tall with the title', (
    tester,
  ) async {
    final story = _story('skipped', 1996, 'Skipped');
    await tester.pumpWidget(
      MaterialApp(
        theme: albumTheme(),
        home: Align(
          alignment: Alignment.topLeft,
          child: ThreadBeatTile(
            beat: YearBeat(year: 1996, stories: [story]),
            focusStoryId: 'other',
            columnWidth: 320,
            filter: const ThreadFilter(personIds: {'nobody'}),
          ),
        ),
      ),
    );

    expect(find.text('Skipped'), findsOneWidget);
    expect(tester.getSize(find.byType(HollowDot)), const Size(12, 12));
    expect(tester.getSize(find.byType(ThreadBeatTile)).height, 44);
    expect(
      find.bySemanticsLabel("Skipped, 1996, doesn't match filters"),
      findsOneWidget,
    );
  });
}

void _tall(WidgetTester tester) {
  tester.view.physicalSize = const Size(800, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Future<void> _key(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyEvent(key);
  await tester.pumpAndSettle();
}

Future<void> _tab(WidgetTester tester, {bool shift = false}) async {
  if (shift) await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
  await tester.sendKeyEvent(LogicalKeyboardKey.tab);
  if (shift) await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
  await tester.pump();
}

bool _threadFocused(WidgetTester tester) {
  return tester
      .widget<Focus>(
        find.descendant(
          of: find.byType(ThreadKeyboard),
          matching: find.byWidgetPredicate(
            (widget) => widget is Focus && widget.autofocus,
          ),
        ),
      )
      .focusNode!
      .hasPrimaryFocus;
}

bool _buttonFocused(WidgetTester tester) {
  return tester
      .widget<TextButton>(find.byKey(const Key('open-story')))
      .focusNode!
      .hasPrimaryFocus;
}

void _expectRing(WidgetTester tester) {
  final ring = tester.widget<Container>(
    find.byKey(const Key('open-story-ring')),
  );
  final border = (ring.decoration! as BoxDecoration).border! as Border;
  expect(ring.padding, const EdgeInsets.all(2));
  expect(border.top.width, 2);
  expect(border.top.color, albumTerracotta);
  expect(
    tester.getRect(find.byKey(const Key('open-story-ring'))).top,
    greaterThan(tester.getRect(find.byType(AlbumHeader)).bottom),
  );
}

double _offset(WidgetTester tester) {
  final scrollable = find.descendant(
    of: find.byType(FamilyThreadPage),
    matching: find.byType(Scrollable),
  );
  return tester.state<ScrollableState>(scrollable).position.pixels;
}

Widget _plain(List<Story> stories) {
  return MaterialApp(
    theme: albumTheme(),
    home: FamilyThreadPage(
      storiesApi: ThreadStories(stories),
      familiesApi: _families,
      currentUserId: () => 'user-1',
      live: FakeTimelineLive(),
    ),
  );
}

Widget _router(List<Story> stories) {
  return MaterialApp.router(
    theme: albumTheme(),
    routerConfig: GoRouter(
      initialLocation: '/',
      routes: [
        GoRoute(
          path: '/',
          builder: (context, state) => FamilyThreadPage(
            storiesApi: ThreadStories(stories),
            familiesApi: _families,
            currentUserId: () => 'user-1',
            live: FakeTimelineLive(),
          ),
        ),
        GoRoute(
          path: '/stories/:storyId',
          builder: (context, state) => Scaffold(
            body: Column(
              children: [
                Text(state.pathParameters['storyId']!),
                TextButton(
                  key: const Key('reader-back'),
                  onPressed: () => context.pop(),
                  child: const Text('Back'),
                ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}

List<Story> _pair({String barnBody = ''}) {
  return [
    _story('barn', 1990, 'Barn', body: barnBody),
    _story('new', 2004, 'Newest', body: 'Kept the letter'),
  ];
}

List<Story> _year() {
  return [
    _story('first', 1996, 'First'),
    _story('second', 1996, 'Second', body: 'Second letter'),
    _story('third', 1996, 'Third'),
    _story('new', 2004, 'Newest'),
  ];
}

List<Story> _span() {
  return [
    _story('a', 1980, 'Old'),
    _story('b', 1988, 'Early'),
    _story('mid', 1996, 'Mid', body: 'Mid letter'),
    _story('c', 2000, 'Late'),
    _story('d', 2004, 'Newest'),
  ];
}

Story _story(
  String id,
  int year,
  String title, {
  String body = '',
  String? placeLabel,
  List<({String id, String name})> people = const [],
  List<String> paths = const [],
}) {
  return Story(
    id: id,
    familyId: 'fam-1',
    authorId: 'author',
    status: StoryStatus.published,
    timeframeStart: DateTime.utc(year, 6, 1),
    datePrecision: StoryDatePrecision.year,
    title: title,
    body: body.isEmpty ? null : body,
    placeLabel: placeLabel,
    people: people,
    photoPaths: paths,
    photoEditVersions: [for (final _ in paths) 0],
  );
}

Future<void> _pumpCard(
  WidgetTester tester,
  Story story, {
  double columnWidth = 360,
  bool phone = false,
  double textScale = 1,
  PhotosGateway Function()? photos,
  ThreadPhotoCache? cache,
}) async {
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
      home: Scaffold(
        body: Align(
          alignment: Alignment.topLeft,
          child: StoryCard(
            story: story,
            columnWidth: columnWidth,
            phone: phone,
            ink: albumInk,
            semanticsLabel: story.title?.trim() ?? '',
            onOpen: () {},
            photos: photos,
            cache: cache,
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

double _browseHeight(double scale) {
  const width = 360.0;
  final photo = width * 3 / 4;
  final date = 12 * scale;
  final title = 24 * 1.2 * scale;
  final chips = 28 * scale;
  return photo + 16 + date + 4 + title + 12 + chips + 12 + 1 + 44 + 16;
}

class _BytesPhotos extends QuietPhotos {
  final calls = <String>[];

  @override
  Future<Uint8List> downloadBytes(String storagePath) async {
    calls.add(storagePath);
    return _png;
  }
}

final _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAIAAACQd1PeAAAADElEQVR4nGP4z8AA'
  'AAMBAQDJ/pLvAAAAAElFTkSuQmCC',
);

final _families = TestFamilies([
  MemberFamily(id: 'fam-1', name: 'Ada', createdAt: DateTime.utc(2020)),
]);
