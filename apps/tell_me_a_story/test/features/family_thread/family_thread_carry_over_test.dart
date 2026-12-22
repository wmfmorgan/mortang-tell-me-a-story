import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:tell_me_a_story/core/router/app_router.dart';
import 'package:tell_me_a_story/core/theme/album_theme.dart';
import 'package:tell_me_a_story/data/families_api.dart';
import 'package:tell_me_a_story/data/family_selection.dart';
import 'package:tell_me_a_story/data/family_thread_density.dart';
import 'package:tell_me_a_story/data/family_thread_open_state.dart';
import 'package:tell_me_a_story/data/family_thread_open_state_store.dart';
import 'package:tell_me_a_story/data/manage_families_api.dart';
import 'package:tell_me_a_story/data/people_api.dart';
import 'package:tell_me_a_story/data/stories_api.dart';
import 'package:tell_me_a_story/features/family_thread/family_thread_page.dart';

import '../../fakes/quiet_stories.dart';
import '../../support/family_thread_surface.dart';
import '../../support/quiet_gateways.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);
  tearDown(FamilySelection.clear);

  testWidgets('origin banner shows for a branch family as on /timeline', (
    tester,
  ) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.binding.setSurfaceSize(const Size(800, 1600));
    const sentence =
        'Every timeline starts with a story. Set the origin story for Ada.';

    await tester.pumpWidget(
      _host(
        stories: ThreadStories([_story('ada-1', 'Ada tale', familyId: 'ada')]),
        families: _branchFamilies(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('timeline-origin-banner')), findsOneWidget);
    expect(find.text(sentence), findsOneWidget);
    expect(find.text('Choose from Parent'), findsOneWidget);

    await tester.pumpWidget(
      _host(
        stories: ThreadStories(const []),
        families: _branchFamilies(),
        pageKey: const ValueKey('empty-branch'),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('timeline-origin-banner')), findsOneWidget);
    expect(find.text(sentence), findsOneWidget);
    expect(
      find.text('No stories yet. Capture the first one for this family.'),
      findsOneWidget,
    );
  });

  testWidgets(
    'family switch reloads stories and restores that family\'s open state',
    (tester) async {
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.binding.setSurfaceSize(const Size(800, 1600));
      final stories = _ByFamily(_branches());
      final store = _MemoryStore(
        saved: {
          'fam-a': const FamilyThreadOpenState(
            density: FamilyThreadDensity.browse,
            storyId: 'a-old',
          ),
          'fam-b': const FamilyThreadOpenState(
            density: FamilyThreadDensity.read,
            storyId: 'b-old',
          ),
        },
      );
      await tester.pumpWidget(
        _host(stories: stories, families: _twoFamilies, store: store),
      );
      await tester.pumpAndSettle();

      expect(stories.listed, ['fam-a']);
      expectOnFocusLine(tester, 'Ada older');
      expect(find.text('Branch older'), findsNothing);

      await tester.tap(find.byKey(const Key('family-menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('family-menu-item-fam-b')));
      await tester.pumpAndSettle();

      expect(stories.listed.first, 'fam-a');
      expect(stories.listed, contains('fam-b'));
      expect(find.text('Ada older'), findsNothing);
      expect(find.text('Ada newest'), findsNothing);
      expectOnFocusLine(tester, 'Branch older');
      expect(_density(tester), FamilyThreadDensity.read);
      expect(find.text('Branch older letter'), findsOneWidget);
    },
  );

  testWidgets('newTimelineOrigin query opens the new branch as on /timeline', (
    tester,
  ) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.binding.setSurfaceSize(const Size(800, 1600));
    final origin = _story(
      'origin',
      'The beginning',
      familyId: 'fam-a',
      year: 1974,
    );
    final families = TestFamilies([
      MemberFamily(id: 'fam-a', name: 'Ada', createdAt: DateTime.utc(2020)),
    ]);
    final hosted = _routerHost(
      stories: ThreadStories([origin]),
      families: families,
      location: '${AppRoutes.familyThread}?newTimelineOrigin=origin',
    );
    addTearDown(hosted.router.dispose);

    await tester.pumpWidget(hosted.app);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('start-timeline-change')), findsOneWidget);
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('start-timeline-year')))
          .controller!
          .text,
      '1974',
    );

    await tester.tap(find.byKey(const Key('start-timeline-cancel')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('start-timeline-dialog')), findsNothing);
    expect(
      hosted.router.routerDelegate.currentConfiguration.uri.path,
      AppRoutes.familyThread,
    );
    expect(
      hosted
          .router
          .routerDelegate
          .currentConfiguration
          .uri
          .queryParameters['newTimelineOrigin'],
      isNull,
    );

    final unknown = _routerHost(
      stories: ThreadStories([origin]),
      families: families,
      location: '${AppRoutes.familyThread}?newTimelineOrigin=missing',
      pageKey: const ValueKey('unknown-origin'),
    );
    addTearDown(unknown.router.dispose);
    await tester.pumpWidget(unknown.app);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('start-timeline-dialog')), findsNothing);
    expect(find.byKey(const Key('start-timeline-change')), findsNothing);
    expect(
      unknown
          .router
          .routerDelegate
          .currentConfiguration
          .uri
          .queryParameters['newTimelineOrigin'],
      isNull,
    );
  });

  testWidgets('Start a timeline state matches /timeline', (tester) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.binding.setSurfaceSize(const Size(800, 1600));
    await tester.pumpWidget(
      _host(
        stories: ThreadStories([
          _story('origin', 'The beginning', familyId: 'fam-a', year: 1974),
        ]),
        families: TestFamilies([
          MemberFamily(id: 'fam-a', name: 'Ada', createdAt: DateTime.utc(2020)),
        ]),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('family-menu')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('family-menu-start-timeline')), findsOneWidget);
    expect(find.text('Add a family branch to Ada'), findsOneWidget);

    await tester.tap(find.byKey(const Key('family-menu-start-timeline')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('start-timeline-picker')), findsOneWidget);
    expect(
      find.byKey(const Key('start-timeline-story-origin')),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('start-timeline-picker-cancel')));
    await tester.pumpAndSettle();

    FamilySelection.remember('bea');
    await tester.pumpWidget(
      _host(
        stories: ThreadStories([
          _story('bea-story', 'Bea', familyId: 'bea', year: 1984),
        ]),
        families: _CarryFamilies(
          mine: [
            MemberFamily(
              id: 'fam-a',
              name: 'Ada',
              createdAt: DateTime.utc(2020),
            ),
          ],
          tree: const [
            TreeFamily(id: 'fam-a', name: 'Ada'),
            TreeFamily(id: 'bea', name: 'Bea'),
          ],
        ),
        pageKey: const ValueKey('tree-read'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('family-menu')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('family-menu-start-timeline')), findsNothing);
    expect(find.text('Manage families'), findsOneWidget);
  });
}

FamilyThreadDensity _density(WidgetTester tester) {
  return tester
      .widget<RadioGroup<FamilyThreadDensity>>(
        find.byType(RadioGroup<FamilyThreadDensity>),
      )
      .groupValue!;
}

Widget _host({
  required StoriesGateway stories,
  required FamiliesGateway families,
  FamilyThreadOpenStateStore? store,
  Key? pageKey,
}) {
  return MaterialApp(
    theme: albumTheme(),
    home: _page(
      stories: stories,
      families: families,
      store: store,
      key: pageKey,
    ),
  );
}

({GoRouter router, Widget app}) _routerHost({
  required StoriesGateway stories,
  required FamiliesGateway families,
  required String location,
  Key? pageKey,
}) {
  final router = GoRouter(
    initialLocation: location,
    routes: [
      GoRoute(
        path: AppRoutes.familyThread,
        builder: (context, state) =>
            _page(stories: stories, families: families, key: pageKey),
      ),
    ],
  );
  return (
    router: router,
    app: MaterialApp.router(theme: albumTheme(), routerConfig: router),
  );
}

FamilyThreadPage _page({
  required StoriesGateway stories,
  required FamiliesGateway families,
  FamilyThreadOpenStateStore? store,
  Key? key,
}) {
  return FamilyThreadPage(
    key: key,
    storiesApi: stories,
    familiesApi: families,
    peopleApi: _People(),
    manageApi: _Manage(),
    openStateStore: store,
    currentUserId: () => 'user-1',
    live: FakeTimelineLive(),
  );
}

class _People extends PeopleGateway with QuietPeopleDefaults {
  @override
  Future<List<Person>> listPeople(String familyId) async => const [];

  @override
  Future<Person> createPerson({
    required String familyId,
    required String name,
    String? about,
    String? email,
    bool passedAway = false,
    List<int>? pictureBytes,
  }) {
    throw UnimplementedError();
  }
}

class _Manage implements ManageFamiliesGateway {
  @override
  Future<String> createBranchFamily({
    required String parentFamilyId,
    required String originStoryId,
    required String name,
    required int branchYear,
    required String ownerUserId,
    List<String> personIds = const [],
  }) async => 'new-family';

  @override
  Future<String> createRootFamily(String name) async => 'root';

  @override
  Future<void> renameFamily({
    required String familyId,
    required String name,
  }) async {}

  @override
  Future<void> addCoOwner({
    required String familyId,
    required String userId,
  }) async {}

  @override
  Future<void> removeCoOwner({
    required String familyId,
    required String userId,
  }) async {}

  @override
  Future<void> removeMember({
    required String familyId,
    required String userId,
  }) async {}

  @override
  Future<void> transferOwnership({
    required String familyId,
    required String newOwnerUserId,
    required String formerOwnerBecomes,
  }) async {}

  @override
  Future<void> softDeleteFamily(String familyId) async {}

  @override
  Future<void> recoverFamily(String familyId) async {}

  @override
  Future<DateTime> resendInvite(String inviteId) async => DateTime.utc(2020);

  @override
  Future<void> revokeInvite(String inviteId) async {}
}

class _MemoryStore extends FamilyThreadOpenStateStore {
  _MemoryStore({Map<String, FamilyThreadOpenState?> saved = const {}})
    : saved = Map<String, FamilyThreadOpenState?>.of(saved);

  final Map<String, FamilyThreadOpenState?> saved;

  @override
  Future<FamilyThreadOpenState?> read({required String familyId}) {
    return Future<FamilyThreadOpenState?>.value(saved[familyId]);
  }

  @override
  Future<void> write({
    required String familyId,
    required FamilyThreadOpenState state,
  }) async {
    saved[familyId] = state;
  }

  @override
  Future<void> remove({required String familyId}) async {
    saved.remove(familyId);
  }
}

class _ByFamily extends QuietStories {
  _ByFamily(this.byFamily);

  final Map<String, List<Story>> byFamily;
  final listed = <String>[];

  @override
  Future<List<Story>> listPublished(String familyId) async {
    listed.add(familyId);
    return byFamily[familyId] ?? const [];
  }
}

class _CarryFamilies extends FamiliesGateway with QuietFamiliesDefaults {
  _CarryFamilies({
    required this.mine,
    required this.tree,
    this.stewarded = const [],
  });

  final List<MemberFamily> mine;
  final List<TreeFamily> tree;
  final List<StewardFamily> stewarded;

  @override
  Future<List<MemberFamily>> listMine() async => mine;

  @override
  Future<List<StewardFamily>> listStewarded() async => stewarded;

  @override
  Future<List<TreeFamily>> listFamilyTree(String familyId) async => tree;
}

_CarryFamilies _branchFamilies() {
  const parent = 'parent';
  return _CarryFamilies(
    mine: [
      MemberFamily(
        id: 'ada',
        name: 'Ada',
        createdAt: DateTime.utc(2020),
        parentFamilyId: parent,
      ),
    ],
    tree: const [
      TreeFamily(id: parent, name: 'Parent'),
      TreeFamily(id: 'ada', name: 'Ada', parentFamilyId: parent),
    ],
    stewarded: const [StewardFamily(id: 'ada', name: 'Ada', role: 'owner')],
  );
}

final _twoFamilies = TestFamilies([
  MemberFamily(id: 'fam-a', name: 'Ada', createdAt: DateTime.utc(2020)),
  MemberFamily(id: 'fam-b', name: 'Branch', createdAt: DateTime.utc(2021)),
]);

Map<String, List<Story>> _branches() {
  return {
    'fam-a': [
      _story('a-old', 'Ada older', familyId: 'fam-a', year: 1990),
      _story('a-new', 'Ada newest', familyId: 'fam-a', year: 2004),
    ],
    'fam-b': [
      _story(
        'b-old',
        'Branch older',
        familyId: 'fam-b',
        year: 1990,
        body: 'Branch older letter',
      ),
      _story(
        'b-new',
        'Branch newest',
        familyId: 'fam-b',
        year: 2004,
        body: 'Branch newest letter',
      ),
    ],
  };
}

Story _story(
  String id,
  String title, {
  required String familyId,
  int year = 2000,
  String? body,
}) {
  return Story(
    id: id,
    familyId: familyId,
    authorId: 'author',
    status: StoryStatus.published,
    timeframeStart: DateTime.utc(year, 6, 1),
    datePrecision: StoryDatePrecision.year,
    title: title,
    body: body,
  );
}
