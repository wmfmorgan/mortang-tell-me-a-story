import 'package:flutter_test/flutter_test.dart';
import 'package:tell_me_a_story/data/family_selection.dart';
import 'package:tell_me_a_story/data/family_thread_density.dart';

import 'thread_filter_test_support.dart';

void main() {
  setUpAll(threadFilterSetUpAll);
  tearDown(FamilySelection.clear);

  for (final entry in [
    (FamilyThreadDensity.read, 'Days'),
    (FamilyThreadDensity.browse, 'Years'),
  ]) {
    testWidgets(
      '${entry.$2} orchard filter from top re-anchors focus on clear',
      (tester) async {
        await withThreadSemantics(tester, () async {
          await pumpNineStoryThread(tester, density: entry.$1);
          await tapMapleRidgeOrchardFilter(tester);
          await elapsed(tester, threadFilterWait);
          await wheelThreadToTop(tester);
          await elapsed(tester, threadFilterWait);
          await tapMapleRidgeOrchardFilter(tester);
          await tester.pumpAndSettle();
          await assertOrchardFocusOnScreen(tester, entry.$1);
        });
      },
    );
  }

  testWidgets('Days full repro from top scroll with orchard filter', (
    tester,
  ) async {
    await withThreadSemantics(tester, () async {
      await pumpNineStoryThread(tester, density: FamilyThreadDensity.read);

      await wheelThreadToTop(tester);
      await elapsed(tester, threadFilterWait);
      await tapMapleRidgeOrchardFilter(tester);
      await elapsed(tester, threadFilterWait);
      await tapMapleRidgeOrchardFilter(tester);
      await elapsed(tester, threadFilterWait);

      await wheelThreadToTop(tester);
      await tapMapleRidgeOrchardFilter(tester);
      expectThreadScrollInRange(tester);
      await tester.pump(threadFilterGap);
      await tapMapleRidgeOrchardFilter(tester);
      await tester.pumpAndSettle();
      expectThreadScrollInRange(tester);
      expect(find.text('9 of 9 stories'), findsOneWidget);
      expect(
        threadTextVisibleInViewport(
          tester,
          threadViewportRect(tester),
          orchardStoryTitle,
        ),
        isTrue,
      );
      await assertOrchardFocusOnScreen(tester, FamilyThreadDensity.read);
    });
  });

  group('fresh load orchard filter', () {
    for (final density in FamilyThreadDensity.values) {
      testWidgets('${density.name} without scrolling first', (tester) async {
        await withThreadSemantics(tester, () async {
          await pumpNineStoryThread(tester, density: density);
          await tapMapleRidgeOrchardFilter(tester);
          await elapsed(tester, threadFilterWait);
          await tapMapleRidgeOrchardFilter(tester);
          await elapsed(tester, threadFilterWait);
          expectThreadScrollInRange(tester);
          await assertOrchardFocusOnScreen(tester, density);
        });
      });
    }
  });
}
