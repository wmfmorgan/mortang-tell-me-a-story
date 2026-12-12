import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:tell_me_a_story/core/theme/album_theme.dart';
import 'package:tell_me_a_story/data/family_thread_density.dart';
import 'package:tell_me_a_story/data/photos_api.dart';
import 'package:tell_me_a_story/data/stories_api.dart';
import 'package:tell_me_a_story/features/family_thread/story_card.dart';
import 'package:tell_me_a_story/features/family_thread/thread_photo_cache.dart';
import 'package:tell_me_a_story/features/family_thread/thread_view.dart';

import '../../support/quiet_gateways.dart';

final Uint8List readCardTestPng = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAIAAACQd1PeAAAADElEQVR4nGP4z8AA'
  'AAMBAQDJ/pLvAAAAAElFTkSuQmCC',
);

class ReadCardTestPhotos extends QuietPhotos {
  ReadCardTestPhotos({this.fail = const {}});

  final Set<String> fail;
  final calls = <String>[];

  @override
  Future<Uint8List> downloadBytes(String storagePath) async {
    calls.add(storagePath);
    if (fail.contains(storagePath)) {
      throw const StorageException('missing', statusCode: '404');
    }
    return readCardTestPng;
  }
}

Story readCardStory(
  String id,
  int year,
  String title, {
  String? body,
  List<String> paths = const [],
  List<String> people = const [],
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
    people: [for (final name in people) (id: name, name: name)],
  );
}

Widget readCardHost(
  Story story, {
  bool showBody = false,
  double areaHeight = 0,
  double columnWidth = 480,
  double? height = 124,
  PhotosGateway Function()? photos,
  ThreadPhotoCache? cache,
  VoidCallback? onOpen,
  String semanticsLabel = 'card',
}) {
  final card = StoryCard(
    story: story,
    columnWidth: columnWidth,
    ink: albumInk,
    semanticsLabel: semanticsLabel,
    showBody: showBody,
    areaHeight: areaHeight,
    onOpen: onOpen,
    photos: photos,
    cache: cache,
  );
  return MaterialApp(
    theme: albumTheme(),
    home: Scaffold(
      body: Align(
        alignment: Alignment.topLeft,
        child: SizedBox(
          height: height,
          width: columnWidth,
          child: card,
        ),
      ),
    ),
  );
}

Widget readThreadHost(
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

Future<void> pumpReadStoryCard(
  WidgetTester tester,
  Story story, {
  required double areaHeight,
  double columnWidth = 560,
}) async {
  await tester.pumpWidget(
    readCardHost(
      story,
      showBody: true,
      areaHeight: areaHeight,
      columnWidth: columnWidth,
      height: null,
      columnWidth: 560,
      photos: ReadCardTestPhotos.new,
      cache: ThreadPhotoCache(),
      onOpen: () {},
    ),
  );
  await tester.pumpAndSettle();
}