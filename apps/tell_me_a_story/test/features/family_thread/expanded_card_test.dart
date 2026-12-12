import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:tell_me_a_story/core/theme/album_theme.dart';
import 'package:tell_me_a_story/data/family_thread_density.dart';
import 'package:tell_me_a_story/data/photos_api.dart';
import 'package:tell_me_a_story/data/stories_api.dart';
import 'package:tell_me_a_story/features/family_thread/quote_card.dart';
import 'package:tell_me_a_story/features/family_thread/stitch_ring.dart';
import 'package:tell_me_a_story/features/family_thread/story_card.dart';
import 'package:tell_me_a_story/features/family_thread/thread_photo_cache.dart';
import 'package:tell_me_a_story/features/family_thread/thread_row_metrics.dart';
import 'package:tell_me_a_story/features/family_thread/thread_view.dart';

import '../../support/quiet_gateways.dart';
import 'open_story_expectations.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  testWidgets('focused card shows the photo, excerpt, and opens the story', (
    tester,
  ) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.binding.setSurfaceSize(const Size(1280, 900));
    var opened = false;
    await tester.pumpWidget(
      _read(
        [
          _story(
            's',
            1996,
            'The new tractor',
            body: 'Rain on the roof.\nThen quiet.\nAnd more.\nStill more.',
            photo: 'a.jpg',
          ),
        ],
        onOpen: () => opened = true,
        photos: _Photos.new,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('expanded-photo')), findsOneWidget);
    expect(find.byType(Image), findsOneWidget);
    expect(find.text('1996'), findsOneWidget);
    expect(find.text('The new tractor'), findsOneWidget);
    final excerpt = _excerpt(tester);
    expect(excerpt.maxLines, 3);
    expect(excerpt.overflow, TextOverflow.ellipsis);
    expect(find.text('Open story'), findsOneWidget);

    await tester.tap(find.byKey(const Key('open-story')));
    await tester.pump();
    expect(opened, isTrue);
  });

  testWidgets('expanded quote art keeps QuoteCard design height', (
    tester,
  ) async {
    final story = _story(
      's',
      1964,
      'Pine Hollow',
      body: 'The barn stood through every winter rain.',
    );
    await _pumpCard(tester, story, areaHeight: 900);
    final artHeight = tester
        .getSize(find.byKey(const Key('expanded-photo')))
        .height;
    expect(artHeight, closeTo(QuoteCard.designHeight, 1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('photo height is at most 45% of the thread area', (tester) async {
    final story = _story(
      's',
      1996,
      'Picnic',
      body: 'Rain on the roof.',
      photo: 'a.jpg',
    );
    const areaHeight = 400.0;
    await _pumpCard(tester, story, areaHeight: areaHeight);
    final photoHeight = tester
        .getSize(find.byKey(const Key('expanded-photo')))
        .height;
    expect(
      photoHeight,
      lessThanOrEqualTo(areaHeight * threadPhotoCapFraction + 1),
    );
    expect(tester.takeException(), isNull);
    expectOpenStoryTarget(tester);
  });

  testWidgets('landmark row clears the focused ring by at least 8', (
    tester,
  ) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.binding.setSurfaceSize(const Size(1280, 900));
    await tester.pumpWidget(
      _read([
        _story('old', 1982, 'Old'),
        _story('mid', 1994, 'Mid', body: 'A longer note for the focused card.'),
      ], focusId: 'mid'),
    );
    await tester.pumpAndSettle();

    final ring = tester.getRect(find.byType(StitchRing));
    final label = tester.getRect(find.text('1990s'));
    expect(ring.top - label.bottom, greaterThanOrEqualTo(8));
  });
}

Text _excerpt(WidgetTester tester) {
  return tester.widget<Text>(find.byKey(const Key('expanded-excerpt')));
}

Future<void> _pumpCard(
  WidgetTester tester,
  Story story, {
  required double areaHeight,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: albumTheme(),
      home: Scaffold(
        body: Align(
          alignment: Alignment.topCenter,
          child: StoryCard(
            story: story,
            ink: albumInk,
            columnWidth: 560,
            areaHeight: areaHeight,
            semanticsLabel: 'card',
            showBody: true,
            onOpen: () {},
            photos: _Photos.new,
            cache: ThreadPhotoCache(),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Widget _read(
  List<Story> stories, {
  String? focusId,
  VoidCallback? onOpen,
  PhotosGateway Function()? photos,
}) {
  return MaterialApp(
    theme: albumTheme(),
    home: Scaffold(
      body: ThreadView(
        stories: stories,
        focusStoryId: focusId ?? stories.last.id,
        density: FamilyThreadDensity.read,
        onOpen: onOpen,
        photos: photos,
        photoCache: photos == null ? null : ThreadPhotoCache(),
      ),
    ),
  );
}

class _Photos extends QuietPhotos {
  @override
  Future<Uint8List> downloadBytes(String storagePath) async => _png;
}

final _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAIAAACQd1PeAAAADElEQVR4nGP4z8AA'
  'AAMBAQDJ/pLvAAAAAElFTkSuQmCC',
);

Story _story(String id, int year, String title, {String? body, String? photo}) {
  return Story(
    id: id,
    familyId: 'family',
    authorId: 'author',
    status: StoryStatus.published,
    timeframeStart: DateTime.utc(year),
    datePrecision: StoryDatePrecision.year,
    title: title,
    body: body,
    photoPaths: photo == null ? const [] : [photo],
    photoEditVersions: photo == null ? const [] : const [0],
  );
}
