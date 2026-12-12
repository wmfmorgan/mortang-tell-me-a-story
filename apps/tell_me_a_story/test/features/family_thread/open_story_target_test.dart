import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:tell_me_a_story/core/theme/album_theme.dart';
import 'package:tell_me_a_story/data/stories_api.dart';
import 'package:tell_me_a_story/features/family_thread/story_card.dart';

import 'open_story_expectations.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  testWidgets(
    'open story keeps visible and hit targets under compact density',
    (tester) async {
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
      for (final filled in [false, true]) {
        await tester.pumpWidget(_host(filled: filled));
        await tester.pumpAndSettle();
        expectOpenStoryTarget(tester);
        await tester.pumpWidget(const SizedBox.shrink());
      }
      debugDefaultTargetPlatformOverride = null;
    },
  );
}

Widget _host({required bool filled}) {
  return MaterialApp(
    theme: albumTheme(),
    home: Scaffold(
      body: Center(child: filled ? _expandedOpen() : _browseOpen()),
    ),
  );
}

Widget _expandedOpen() {
  return StoryCard(
    story: _story(),
    ink: albumInk,
    columnWidth: 560,
    threadWidth: 1280,
    areaHeight: 400,
    semanticsLabel: 'card',
    showBody: true,
    onOpen: () {},
  );
}

Widget _browseOpen() {
  return StoryCard(
    story: _story(),
    ink: albumInk,
    columnWidth: 360,
    semanticsLabel: 'card',
    showBody: false,
    onOpen: () {},
  );
}

Story _story() {
  return Story(
    id: 's',
    familyId: 'fam',
    authorId: 'author',
    status: StoryStatus.published,
    timeframeStart: DateTime.utc(1996, 1, 1),
    title: 'Title',
    photoPaths: const ['a.jpg'],
  );
}
