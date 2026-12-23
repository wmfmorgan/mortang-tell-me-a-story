import 'package:flutter_test/flutter_test.dart';
import 'package:tell_me_a_story/data/family_selection.dart';
import 'package:tell_me_a_story/data/family_thread_density.dart';

import '../../support/family_thread_surface.dart';
import 'thread_filter_test_support.dart';

void main() {
  setUpAll(threadFilterSetUpAll);
  tearDown(FamilySelection.clear);

  testWidgets(
    'Years search keeps rested 1964 focus when all stories still match',
    (tester) async {
      await withThreadSemantics(tester, () async {
        await pumpNineStoryThread(
          tester,
          density: FamilyThreadDensity.browse,
          openStateStore: FilterTestOpenStore(
            's1984',
            density: FamilyThreadDensity.browse,
          ),
        );

        await restOnOldestAfterScroll(tester);

        await enterThreadSearch(tester, 'M');
        await elapsed(tester, threadFilterWait);
        await tester.pumpAndSettle();
        expectScrubberDecade(tester, '1960s');
        expectOnFocusLine(tester, schoolBellTitle);

        await enterThreadSearch(tester, 'Pine');
        await tester.pumpAndSettle();
        expectScrubberDecade(tester, '1960s');
        expectOnFocusLine(tester, schoolBellTitle);

        await enterThreadSearch(tester, 'Orchard Picnic');
        await tester.pumpAndSettle();
        expectScrubberDecade(tester, '2000s');
        expectOnFocusLine(tester, orchardStoryTitle);
      });
    },
  );

  testWidgets('Days search keeps rested focus while query still matches', (
    tester,
  ) async {
    await withThreadSemantics(tester, () async {
      await pumpNineStoryThread(
        tester,
        density: FamilyThreadDensity.read,
        openStateStore: FilterTestOpenStore(
          's1984',
          density: FamilyThreadDensity.read,
        ),
      );
      await restOnOldestAfterScroll(tester);

      await enterThreadSearch(tester, 'M');
      await elapsed(tester, threadFilterWait);
      await tester.pumpAndSettle();
      expectScrubberDecade(tester, '1960s');
      expectOnFocusLine(tester, schoolBellTitle);

      await enterThreadSearch(tester, 'Pine Hollow');
      await tester.pumpAndSettle();
      expectScrubberDecade(tester, '1960s');
      expectOnFocusLine(tester, schoolBellTitle);
    });
  });

  testWidgets(
    'Decades search keeps rested decade while rested story still matches',
    (tester) async {
      await withThreadSemantics(tester, () async {
        await pumpNineStoryThread(
          tester,
          density: FamilyThreadDensity.overview,
          openStateStore: FilterTestOpenStore(
            's2003',
            density: FamilyThreadDensity.overview,
          ),
        );
        await restOnOldestAfterScroll(tester);

        await enterThreadSearch(tester, 'M');
        await elapsed(tester, threadFilterWait);
        await tester.pumpAndSettle();
        expectScrubberDecade(tester, '1960s');

        await enterThreadSearch(tester, 'Orchard Picnic');
        await tester.pumpAndSettle();
        expectScrubberDecade(tester, '2000s');
      });
    },
  );

  for (final entry in [
    (FamilyThreadDensity.read, 'Days'),
    (FamilyThreadDensity.browse, 'Years'),
    (FamilyThreadDensity.overview, 'Decades'),
  ]) {
    testWidgets(
      '${entry.$2} first Orchard Picnic search retargets then clear keeps orchard',
      (tester) async {
        await withThreadSemantics(tester, () async {
          await pumpNineStoryThread(
            tester,
            density: entry.$1,
            openStateStore: FilterTestOpenStore('s1984', density: entry.$1),
          );
          await restOnOldestAfterScroll(tester);

          await enterThreadSearch(tester, 'Orchard Picnic');
          await elapsed(tester, threadFilterWait);
          await tester.pumpAndSettle();
          expectScrubberDecade(tester, '2000s');
          if (entry.$1 == FamilyThreadDensity.overview) {
            final viewport = threadViewportRect(tester);
            expect(
              threadTextVisibleInViewport(tester, viewport, '2000s'),
              isTrue,
            );
          } else {
            expectOnFocusLine(tester, orchardStoryTitle);
          }

          await clearThreadSearch(tester);
          await tester.pumpAndSettle();
          expectScrubberDecade(tester, '2000s');
          if (entry.$1 == FamilyThreadDensity.overview) {
            final viewport = threadViewportRect(tester);
            expect(
              threadTextVisibleInViewport(tester, viewport, '2000s'),
              isTrue,
            );
          } else {
            expectOnFocusLine(tester, orchardStoryTitle);
          }
        });
      },
    );
  }

  for (final entry in [
    (FamilyThreadDensity.read, 'Days'),
    (FamilyThreadDensity.browse, 'Years'),
  ]) {
    testWidgets(
      '${entry.$2} clear search after rest in another decade keeps rested story',
      (tester) async {
        await withThreadSemantics(tester, () async {
          await pumpNineStoryThread(
            tester,
            density: entry.$1,
            openStateStore: FilterTestOpenStore('s1984', density: entry.$1),
          );
          await enterThreadSearch(tester, 'M');
          await elapsed(tester, threadFilterWait);
          await tester.pumpAndSettle();

          await wheelThreadToTop(tester);
          await elapsed(tester, threadFilterWait);
          expectScrubberDecade(tester, '1960s');

          await clearThreadSearch(tester);
          await tester.pumpAndSettle();
          expectScrubberDecade(tester, '1960s');
          if (entry.$1 == FamilyThreadDensity.read) {
            expectOnFocusLine(tester, schoolBellTitle);
          } else {
            expectOnFocusLine(tester, schoolBellTitle);
          }
        });
      },
    );
  }
}
