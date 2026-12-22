import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:tell_me_a_story/app.dart';
import 'package:tell_me_a_story/core/router/app_router.dart';
import 'package:tell_me_a_story/core/router/auth_refresh.dart';
import 'package:tell_me_a_story/data/family_selection.dart';
import 'package:tell_me_a_story/data/family_thread_density.dart';
import 'package:tell_me_a_story/data/invite_api.dart';
import 'package:tell_me_a_story/data/stories_api.dart';
import 'package:tell_me_a_story/features/auth/invite_sign_in_page.dart';
import 'package:tell_me_a_story/features/family_thread/family_thread_page.dart';
import 'package:tell_me_a_story/features/timeline/timeline_page.dart';

import '../../fakes/fake_invite_api.dart';
import '../../support/family_thread_surface.dart';
import '../../support/test_app_router.dart';

FamilyThreadDensity _density(WidgetTester tester) {
  return tester
      .widget<RadioGroup<FamilyThreadDensity>>(
        find.byType(RadioGroup<FamilyThreadDensity>),
      )
      .groupValue!;
}

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);
  tearDown(FamilySelection.clear);

  testWidgets('timeline builds FamilyThreadPage', (tester) async {
    final auth = AuthRefresh(initiallySignedIn: true);
    final router = testAppRouter(authRefresh: auth);
    addTearDown(auth.dispose);
    addTearDown(router.dispose);

    await tester.pumpWidget(TellMeAStoryApp(router: router));
    await tester.pumpAndSettle();

    router.go(AppRoutes.timeline);
    await tester.pumpAndSettle();

    expect(router.state.uri.path, AppRoutes.timeline);
    expect(find.byType(FamilyThreadPage), findsOneWidget);
    expect(find.byType(TimelinePage), findsNothing);
  });

  testWidgets('family-thread redirects to timeline', (tester) async {
    final auth = AuthRefresh(initiallySignedIn: true);
    final router = testAppRouter(authRefresh: auth);
    addTearDown(auth.dispose);
    addTearDown(router.dispose);

    await tester.pumpWidget(TellMeAStoryApp(router: router));
    await tester.pumpAndSettle();

    router.go(AppRoutes.familyThread);
    await tester.pumpAndSettle();

    expect(router.state.uri.path, AppRoutes.timeline);
    expect(find.byType(FamilyThreadPage), findsOneWidget);
    expect(find.byType(TimelinePage), findsNothing);
  });

  testWidgets(
    'view=decades keeps Overview when strip runs before stories load',
    (tester) async {
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.binding.setSurfaceSize(const Size(800, 1600));
      final storiesCompleter = Completer<List<Story>>();
      final rows = [
        threadStory('older', 1990, 'Older'),
        threadStory('newer', 2004, 'Newer'),
      ];
      final auth = AuthRefresh(initiallySignedIn: true);
      final router = testAppRouter(
        authRefresh: auth,
        storiesApi: ThreadStories(rows, pending: storiesCompleter.future),
      );
      addTearDown(auth.dispose);
      addTearDown(router.dispose);

      await tester.pumpWidget(TellMeAStoryApp(router: router));
      await tester.pumpAndSettle();

      router.go('${AppRoutes.timeline}?view=decades');
      await tester.pump();
      await tester.pump();
      expect(router.state.uri.queryParameters['view'], isNull);

      storiesCompleter.complete(rows);
      await tester.pumpAndSettle();

      expect(find.byType(FamilyThreadPage), findsOneWidget);
      expect(_density(tester), FamilyThreadDensity.overview);

      router.go(AppRoutes.familyLanding);
      await tester.pumpAndSettle();
      router.go(AppRoutes.timeline);
      await tester.pumpAndSettle();
      expect(_density(tester), isNot(FamilyThreadDensity.overview));
    },
  );

  testWidgets('view=decades opens Overview once', (tester) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.binding.setSurfaceSize(const Size(800, 1600));
    final auth = AuthRefresh(initiallySignedIn: true);
    final router = testAppRouter(
      authRefresh: auth,
      storiesApi: ThreadStories([
        threadStory('older', 1990, 'Older'),
        threadStory('newer', 2004, 'Newer'),
      ]),
    );
    addTearDown(auth.dispose);
    addTearDown(router.dispose);

    await tester.pumpWidget(TellMeAStoryApp(router: router));
    await tester.pumpAndSettle();

    router.go('${AppRoutes.timeline}?view=decades');
    await tester.pumpAndSettle();

    expect(find.byType(FamilyThreadPage), findsOneWidget);
    expect(_density(tester), FamilyThreadDensity.overview);
    expect(router.state.uri.queryParameters['view'], isNull);
    expect(find.text('Timeline'), findsWidgets);
    expect(find.byKey(const Key('header-nav-timeline')), findsOneWidget);

    await tester.tap(find.text('Read'));
    await tester.pumpAndSettle();
    expect(_density(tester), FamilyThreadDensity.read);

    router.go(AppRoutes.familyLanding);
    await tester.pumpAndSettle();
    router.go(AppRoutes.timeline);
    await tester.pumpAndSettle();
    expect(_density(tester), isNot(FamilyThreadDensity.overview));

    await tester.tap(find.byKey(const Key('header-nav-timeline')));
    await tester.pumpAndSettle();
    expect(_density(tester), FamilyThreadDensity.overview);
    expect(router.state.uri.queryParameters['view'], isNull);
  });

  testWidgets(
    'timeline invite query hands off to invite flow and FamilyThreadPage never builds',
    (tester) async {
      final auth = AuthRefresh(initiallySignedIn: false);
      final router = createAppRouter(
        authRefresh: auth,
        inviteApi: FakeInviteApi(),
        inviteLinkApi: _InviteLink(),
      );
      addTearDown(auth.dispose);
      addTearDown(router.dispose);

      await tester.pumpWidget(TellMeAStoryApp(router: router));
      await tester.pumpAndSettle();

      router.go('${AppRoutes.timeline}?invite=family-token');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(router.state.uri.path, '/invite/family-token');
      expect(find.byType(InviteSignInPage), findsOneWidget);
      expect(find.byType(FamilyThreadPage), findsNothing);
      expect(find.byType(TimelinePage), findsNothing);
    },
  );

  test('no widget links to /family-thread', () {
    final libDir = Directory('lib');
    expect(
      libDir.existsSync(),
      isTrue,
      reason: 'run from apps/tell_me_a_story',
    );
    final hits = <String>[];
    for (final entity in libDir.listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      final relative = _libRelative(entity.path);
      if (relative == 'core/router/app_router.dart') continue;
      // The page hosted at /family-thread names its own route to strip
      // ?newTimelineOrigin= (P6b). That is not a link to the route.
      if (relative == 'features/family_thread/family_thread_page.dart') {
        continue;
      }
      final source = entity.readAsStringSync();
      if (source.contains('AppRoutes.familyThread') ||
          source.contains('/family-thread')) {
        hits.add(relative);
      }
    }
    expect(hits, isEmpty);
  });
}

class _InviteLink implements InviteLinkGateway {
  @override
  Future<InvitePreview> validateInviteToken(String token) async {
    return const InvitePreview(valid: true, familyName: 'Family');
  }
}

String _libRelative(String path) {
  final normalized = path.replaceAll('\\', '/');
  const marker = 'lib/';
  final index = normalized.lastIndexOf('/$marker');
  if (index >= 0) return normalized.substring(index + marker.length + 1);
  if (normalized.startsWith(marker)) {
    return normalized.substring(marker.length);
  }
  return normalized;
}
