import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:tell_me_a_story/features/family_thread/quote_card.dart';
import 'package:tell_me_a_story/features/family_thread/stitch_ring.dart';
import 'package:tell_me_a_story/features/family_thread/story_card.dart';
import 'package:tell_me_a_story/features/family_thread/thread_row_metrics.dart';

import 'open_story_expectations.dart';
import 'read_card_test_support.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  testWidgets('focused card shows the photo, excerpt, and opens the story', (
    tester,
  ) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.binding.setSurfaceSize(const Size(1280, 900));
    var opened = false;
    await tester.pumpWidget(
      readThreadHost(
        [
          readCardStory(
            's',
            1996,
            'The new tractor',
            body: 'Rain on the roof.\nThen quiet.\nAnd more.\nStill more.',
            paths: const ['a.jpg'],
          ),
        ],
        onOpen: () => opened = true,
        photos: ReadCardTestPhotos.new,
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
    final story = readCardStory(
      's',
      1964,
      'Pine Hollow',
      body: 'The barn stood through every winter rain.',
    );
    await pumpReadStoryCard(tester, story, areaHeight: 900);
    final artHeight = tester
        .getSize(find.byKey(const Key('expanded-photo')))
        .height;
    expect(artHeight, closeTo(QuoteCard.designHeight, 1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('photo height is at most 45% of the thread area', (tester) async {
    final story = readCardStory(
      's',
      1996,
      'Picnic',
      body: 'Rain on the roof.',
      paths: const ['a.jpg'],
    );
    const areaHeight = 400.0;
    await pumpReadStoryCard(tester, story, areaHeight: areaHeight);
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
      readThreadHost([
        readCardStory('old', 1982, 'Old'),
        readCardStory('mid', 1994, 'Mid', body: 'A longer note for the focused card.'),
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