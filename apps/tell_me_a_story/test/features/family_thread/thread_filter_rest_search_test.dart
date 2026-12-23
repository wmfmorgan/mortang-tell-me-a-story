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
        // ignore: avoid_print
        await enterThreadSearch(tester, 'M');
        await elapsed(tester, threadFilterWait);
        await tester.pumpAndSettle();
        expectScrubberDecade(tester, '1960s');

        await enterThreadSearch(tester, 'Pine');
        await tester.pumpAndSettle();
        expectScrubberDecade(tester, '1960s');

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

      await enterThreadSearch(tester, 'Pine Hollow');
      await tester.pumpAndSettle();
      expectScrubberDecade(tester, '1960s');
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
}
