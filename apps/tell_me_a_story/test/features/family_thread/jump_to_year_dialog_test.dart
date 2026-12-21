import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:tell_me_a_story/core/theme/album_theme.dart';
import 'package:tell_me_a_story/data/family_selection.dart';
import 'package:tell_me_a_story/data/family_thread_density.dart';
import 'package:tell_me_a_story/data/stories_api.dart';
import 'package:tell_me_a_story/features/family_thread/family_thread_copy.dart';
import 'package:tell_me_a_story/features/family_thread/family_thread_page.dart';
import 'package:tell_me_a_story/features/family_thread/jump_to_year_button.dart';
import 'package:tell_me_a_story/features/family_thread/jump_to_year_dialog.dart';
import 'package:tell_me_a_story/features/family_thread/thread_filter.dart';
import 'package:tell_me_a_story/features/family_thread/thread_view.dart';
import 'package:tell_me_a_story/features/family_thread/time_scrubber.dart';

import '../../support/family_thread_surface.dart';
import '../../support/quiet_gateways.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);
  tearDown(FamilySelection.clear);

  testWidgets('desktop jump button is 44 by 44 and 12 below the pill', (
    tester,
  ) async {
    await tester.pumpWidget(_dial());
    final pill = tester.getRect(find.byKey(const Key('scrubber-pill')));
    final button = tester.getRect(find.byType(JumpToYearButton));
    expect(button.width, closeTo(44, 0.5));
    expect(button.height, closeTo(44, 0.5));
    expect(button.top - pill.bottom, closeTo(12, 0.5));
  });

  testWidgets(
    'phone jump button is 44 by 44, 8 after the pill, 16 from the right',
    (tester) async {
      await tester.pumpWidget(_phoneDial());
      final strip = tester.getRect(find.byType(TimeScrubber));
      final pill = tester.getRect(find.byKey(const Key('scrubber-pill')));
      final button = tester.getRect(find.byType(JumpToYearButton));
      expect(button.width, closeTo(44, 0.5));
      expect(button.height, closeTo(44, 0.5));
      expect(button.left - pill.right, closeTo(8, 0.5));
      expect(strip.right - button.right, closeTo(16, 0.5));
      expect(button.center.dy, closeTo(strip.center.dy, 0.5));
    },
  );

  testWidgets('jump button stays 44 by 44 at 200 percent text', (tester) async {
    await tester.pumpWidget(_dial(textScaler: const TextScaler.linear(2)));
    final button = tester.getRect(find.byType(JumpToYearButton));
    expect(button.width, closeTo(44, 0.5));
    expect(button.height, closeTo(44, 0.5));
    expect(tester.takeException(), isNull);
  });

  testWidgets('jump button semantics label is Jump to year', (tester) async {
    final handle = tester.ensureSemantics();
    try {
      await tester.pumpWidget(_dial());
      expect(
        find.bySemanticsLabel(FamilyThreadCopy.jumpToYear),
        findsOneWidget,
      );
      final data = tester
          .getSemantics(find.bySemanticsLabel(FamilyThreadCopy.jumpToYear))
          .getSemanticsData();
      expect(data.flagsCollection.isButton, isTrue);
    } finally {
      handle.dispose();
    }
  });

  testWidgets('jump button is enabled when stories are loaded', (tester) async {
    await tester.pumpWidget(_dial());
    final button = tester.widget<JumpToYearButton>(
      find.byType(JumpToYearButton),
    );
    expect(button.onPressed, isNotNull);
  });

  testWidgets('jump button is enabled for a single decade', (tester) async {
    await tester.pumpWidget(
      _dial(stories: [threadStory('only', 1994, 'Only')], focusId: 'only'),
    );
    final button = tester.widget<JumpToYearButton>(
      find.byType(JumpToYearButton),
    );
    expect(button.onPressed, isNotNull);
  });

  testWidgets('jump button is disabled while loading', (tester) async {
    await tester.pumpWidget(_dial(stories: const [], loading: true));
    expect(find.byType(JumpToYearButton), findsOneWidget);
    final button = tester.widget<JumpToYearButton>(
      find.byType(JumpToYearButton),
    );
    expect(button.onPressed, isNull);
  });

  testWidgets('jump button is hidden when the family has no stories', (
    tester,
  ) async {
    await tester.pumpWidget(_page(const []));
    await tester.pumpAndSettle();
    expect(find.byType(JumpToYearButton), findsNothing);
    expect(find.bySemanticsLabel(FamilyThreadCopy.jumpToYear), findsNothing);
  });

  testWidgets('dialog uses parchment fill, modal border and radius 16', (
    tester,
  ) async {
    await _openDialog(tester);
    final shell = tester.widget<DecoratedBox>(
      find.byKey(const Key('jump-to-year-dialog')),
    );
    final decoration = shell.decoration as BoxDecoration;
    expect(decoration.color, albumParchment);
    expect(decoration.borderRadius, BorderRadius.circular(16));
    final border = decoration.border! as Border;
    expect(border.top.color, albumModalBorder);
    expect(border.top.width, 1);
    expect(decoration.boxShadow, isNull);
  });

  testWidgets('dialog shows title, Year label, helper span, Go and Cancel', (
    tester,
  ) async {
    await _openDialog(tester);
    expect(
      find.descendant(
        of: find.byType(JumpToYearDialog),
        matching: find.text(FamilyThreadCopy.jumpToYear),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byType(JumpToYearDialog),
        matching: find.text(FamilyThreadCopy.jumpYearLabel),
      ),
      findsOneWidget,
    );
    expect(find.text('1952–2024'), findsOneWidget);
    expect(find.text(FamilyThreadCopy.jumpGo), findsOneWidget);
    expect(find.text(FamilyThreadCopy.jumpCancel), findsOneWidget);
    final go = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, FamilyThreadCopy.jumpGo),
    );
    expect(go.style?.backgroundColor?.resolve({}), albumTerracotta);
  });

  testWidgets('abc shows Enter a year like 1975. and stays open', (
    tester,
  ) async {
    await _openDialog(tester);
    await tester.enterText(find.byType(TextField), 'abc');
    await tester.tap(find.text(FamilyThreadCopy.jumpGo));
    await tester.pump();
    expect(find.text(FamilyThreadCopy.jumpInvalidYear), findsOneWidget);
    expect(find.byType(JumpToYearDialog), findsOneWidget);
  });

  testWidgets('empty year shows Enter a year like 1975. and stays open', (
    tester,
  ) async {
    await _openDialog(tester);
    await tester.tap(find.text(FamilyThreadCopy.jumpGo));
    await tester.pump();
    expect(find.text(FamilyThreadCopy.jumpInvalidYear), findsOneWidget);
    expect(find.byType(JumpToYearDialog), findsOneWidget);
  });

  testWidgets('enter submits a valid year', (tester) async {
    String? jumped;
    await _openDialog(tester, onJump: (id) => jumped = id);
    await tester.enterText(find.byType(TextField), '1975');
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(find.byType(JumpToYearDialog), findsNothing);
    expect(jumped, 'mid');
  });

  testWidgets('esc closes the dialog and focus returns to Jump to year', (
    tester,
  ) async {
    await tester.pumpWidget(_dial());
    tester
        .widget<JumpToYearButton>(find.byType(JumpToYearButton))
        .focusNode
        .requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(find.byType(JumpToYearDialog), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await _expectJumpFocusAfterDialogClose(tester);
  });

  testWidgets(
    'cancel closes without commit and focus returns to Jump to year',
    (tester) async {
      var committed = false;
      await tester.pumpWidget(_dial(onCommit: (_) => committed = true));
      await tester.tap(find.byType(JumpToYearButton));
      await tester.pumpAndSettle();
      await tester.tap(find.text(FamilyThreadCopy.jumpCancel));
      await _expectJumpFocusAfterDialogClose(tester);
      expect(committed, isFalse);
    },
  );

  testWidgets(
    'tab to Cancel and enter closes without commit and restores Jump focus',
    (tester) async {
      var committed = false;
      await _openDialog(tester, onJump: (_) => committed = true);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await _expectJumpFocusAfterDialogClose(tester);
      expect(committed, isFalse);
    },
  );

  testWidgets(
    'valid go restores Jump to year focus after route and scroll settle',
    (tester) async {
      await tester.pumpWidget(_dial());
      tester
          .widget<JumpToYearButton>(find.byType(JumpToYearButton))
          .focusNode
          .requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '1975');
      await tester.tap(find.text(FamilyThreadCopy.jumpGo));
      await _expectJumpFocusAfterDialogClose(tester);
    },
  );

  testWidgets(
    'valid year enter in field commits and restores Jump to year focus',
    (tester) async {
      await tester.pumpWidget(_dial());
      tester
          .widget<JumpToYearButton>(find.byType(JumpToYearButton))
          .focusNode
          .requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '1975');
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await _expectJumpFocusAfterDialogClose(tester);
    },
  );

  testWidgets('1800 clamps to the oldest matching story', (tester) async {
    await tester.pumpWidget(
      _page([
        threadStory('early', 1952, 'Early'),
        threadStory('mid', 1975, 'Mid'),
        threadStory('now', 2024, 'Now'),
      ]),
    );
    await tester.pumpAndSettle();
    await _jump(tester, '1800');
    expectOnFocusLine(tester, 'Early');
  });

  testWidgets('3000 clamps to the newest matching story', (tester) async {
    await tester.pumpWidget(
      _page([
        threadStory('early', 1952, 'Early'),
        threadStory('mid', 1975, 'Mid'),
        threadStory('now', 2024, 'Now'),
      ]),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('1950s'));
    await tester.pumpAndSettle();
    await _jump(tester, '3000');
    expectOnFocusLine(tester, 'Now');
  });

  testWidgets('filtered year jumps to the nearest matching story', (
    tester,
  ) async {
    await tester.pumpWidget(
      _page([
        _person('old', 1952, 'Old', 'ada'),
        _person('mid', 1976, 'Mid', 'ada'),
        _person('late', 1995, 'Late', 'bea'),
        _person('now', 2024, 'Now', 'ada'),
      ], filter: const ThreadFilter(personIds: {'ada'})),
    );
    await tester.pumpAndSettle();
    await _jump(tester, '1995');
    expectOnFocusLine(tester, 'Mid');
  });

  testWidgets('zero filter matches shows FT-18 and keeps the dialog open', (
    tester,
  ) async {
    await tester.pumpWidget(
      _page([
        _person('old', 1952, 'Old', 'ada'),
        _person('now', 2024, 'Now', 'ada'),
      ], filter: const ThreadFilter(personIds: {'bea'})),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byType(JumpToYearButton));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '1975');
    await tester.tap(find.text(FamilyThreadCopy.jumpGo));
    await tester.pump();
    expect(
      find.descendant(
        of: find.byType(JumpToYearDialog),
        matching: find.text(FamilyThreadCopy.noMatch),
      ),
      findsOneWidget,
    );
    expect(find.byType(JumpToYearDialog), findsOneWidget);
  });

  testWidgets('go focuses nearest matching story in time at current density', (
    tester,
  ) async {
    await tester.pumpWidget(
      _page([
        threadStory('early', 1952, 'Early'),
        threadStory('mid', 1975, 'Mid'),
        threadStory('now', 2024, 'Now'),
      ]),
    );
    await tester.pumpAndSettle();
    expect(_density(tester), FamilyThreadDensity.browse);
    await _jump(tester, '1975');
    expectOnFocusLine(tester, 'Mid');
    expect(_density(tester), FamilyThreadDensity.browse);
  });

  testWidgets('jump uses 250ms scroll and cuts under reduced motion', (
    tester,
  ) async {
    await tester.pumpWidget(
      _page([
        threadStory('early', 1952, 'Early'),
        threadStory('mid', 1975, 'Mid'),
        threadStory('now', 2024, 'Now'),
      ]),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byType(JumpToYearButton));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '1952');
    await tester.tap(find.text(FamilyThreadCopy.jumpGo));
    await tester.pump();
    final start = _threadPixels(tester);
    await tester.pump(const Duration(milliseconds: 200));
    expect((_threadPixels(tester) - start).abs(), greaterThan(1));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();
    expectOnFocusLine(tester, 'Early');

    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pumpWidget(
      _page([
        threadStory('early', 1952, 'Early'),
        threadStory('mid', 1975, 'Mid'),
        threadStory('now', 2024, 'Now'),
      ]),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byType(JumpToYearButton));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '1952');
    await tester.tap(find.text(FamilyThreadCopy.jumpGo));
    await tester.pump();
    expectOnFocusLine(tester, 'Early');
  });

  testWidgets('wide tab order moves from Density to Jump to year to thread', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(800, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      _page([
        threadStory('early', 1952, 'Early'),
        threadStory('now', 2024, 'Now'),
      ], window: const Size(800, 900)),
    );
    await tester.pumpAndSettle();

    tester
        .widget<JumpToYearButton>(find.byType(JumpToYearButton))
        .focusNode
        .unfocus();
    final density = find.byKey(const Key('density-segment-Browse'));
    Focus.of(tester.element(density)).requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(
      tester
          .widget<JumpToYearButton>(find.byType(JumpToYearButton))
          .focusNode
          .hasFocus,
      isTrue,
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(
      tester
          .widget<JumpToYearButton>(find.byType(JumpToYearButton))
          .focusNode
          .hasFocus,
      isFalse,
    );
    final focusContext = FocusManager.instance.primaryFocus?.context;
    expect(focusContext, isNotNull);
    expect(
      focusContext!.findAncestorWidgetOfExactType<ThreadView>(),
      isNotNull,
    );
  });
}

Future<void> _waitForJumpPrimaryFocus(WidgetTester tester) async {
  final node = tester
      .widget<JumpToYearButton>(find.byType(JumpToYearButton))
      .focusNode;
  for (var i = 0; i < 80; i++) {
    if (node.hasPrimaryFocus) return;
    await tester.pump(const Duration(milliseconds: 16));
  }
  fail(
    'jump never took primary focus; primary=${FocusManager.instance.primaryFocus?.debugLabel}',
  );
}

Future<void> _expectJumpFocusAfterDialogClose(WidgetTester tester) async {
  await tester.pumpAndSettle(const Duration(milliseconds: 300));
  expect(find.byType(JumpToYearDialog), findsNothing);
  await _waitForJumpPrimaryFocus(tester);
  _expectJumpButtonFocused(tester);
  await tester.sendKeyEvent(LogicalKeyboardKey.enter);
  await tester.pumpAndSettle();
  expect(find.byType(JumpToYearDialog), findsOneWidget);
  await tester.sendKeyEvent(LogicalKeyboardKey.escape);
  await tester.pumpAndSettle(const Duration(milliseconds: 300));
}

void _expectJumpButtonFocused(WidgetTester tester) {
  final node = tester
      .widget<JumpToYearButton>(find.byType(JumpToYearButton))
      .focusNode;
  expect(node.hasPrimaryFocus, isTrue);
  final rings = find.descendant(
    of: find.byType(JumpToYearButton),
    matching: find.byType(DecoratedBox),
  );
  var foundTerracottaRing = false;
  for (final match in rings.evaluate()) {
    final box = match.widget as DecoratedBox;
    final decoration = box.decoration;
    if (decoration is! BoxDecoration) continue;
    final border = decoration.border;
    if (border is! Border) continue;
    if (border.top.width == 2 && border.top.color == albumTerracotta) {
      foundTerracottaRing = true;
      break;
    }
  }
  expect(foundTerracottaRing, isTrue);
}

Future<void> _openDialog(
  WidgetTester tester, {
  ValueChanged<String>? onJump,
}) async {
  await tester.pumpWidget(_dial(onCommit: onJump));
  await tester.tap(find.byType(JumpToYearButton));
  await tester.pumpAndSettle();
}

Future<void> _jump(WidgetTester tester, String year) async {
  await tester.tap(find.byType(JumpToYearButton));
  await tester.pumpAndSettle();
  await tester.enterText(find.byType(TextField), year);
  await tester.tap(find.text(FamilyThreadCopy.jumpGo));
  await tester.pumpAndSettle();
}

Widget _dial({
  List<Story>? stories,
  String focusId = 'now',
  bool loading = false,
  TextScaler textScaler = TextScaler.noScaling,
  ValueChanged<String>? onCommit,
}) {
  final rows =
      stories ??
      [
        threadStory('early', 1952, 'Early'),
        threadStory('mid', 1975, 'Mid'),
        threadStory('now', 2024, 'Now'),
      ];
  return MaterialApp(
    theme: albumTheme(),
    builder: (context, child) {
      return MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: textScaler),
        child: child!,
      );
    },
    home: Scaffold(
      body: SizedBox(
        width: 56,
        height: 560,
        child: TimeScrubber(
          stories: rows,
          focusStoryId: focusId,
          vertical: true,
          loading: loading,
          onPreview: (_) {},
          onCommit: onCommit ?? (_) {},
        ),
      ),
    ),
  );
}

Widget _phoneDial() {
  return MaterialApp(
    theme: albumTheme(),
    home: Scaffold(
      body: SizedBox(
        width: 390,
        height: 56,
        child: TimeScrubber(
          stories: [
            threadStory('early', 1952, 'Early'),
            threadStory('now', 2024, 'Now'),
          ],
          focusStoryId: 'now',
          vertical: false,
          onPreview: (_) {},
          onCommit: (_) {},
        ),
      ),
    ),
  );
}

Widget _page(
  List<Story> stories, {
  ThreadFilter filter = ThreadFilter.cleared,
  Size? window,
}) {
  return MaterialApp(
    theme: albumTheme(),
    builder: (context, child) {
      if (window == null) return child!;
      return MediaQuery(
        data: MediaQuery.of(context).copyWith(size: window),
        child: child!,
      );
    },
    home: FamilyThreadPage(
      storiesApi: ThreadStories(stories),
      familiesApi: TestFamilies.member(),
      currentUserId: () => 'user-1',
      initialFilter: filter,
      live: FakeTimelineLive(),
    ),
  );
}

Story _person(String id, int year, String title, String personId) {
  return Story(
    id: id,
    familyId: 'fam-1',
    authorId: 'author',
    status: StoryStatus.published,
    timeframeStart: DateTime.utc(year, 6, 1),
    datePrecision: StoryDatePrecision.year,
    title: title,
    personIds: [personId],
  );
}

double _threadPixels(WidgetTester tester) {
  return tester
      .state<ScrollableState>(
        find.descendant(
          of: find.byType(ThreadView),
          matching: find.byType(Scrollable),
        ),
      )
      .position
      .pixels;
}

FamilyThreadDensity _density(WidgetTester tester) {
  return tester
      .widget<RadioGroup<FamilyThreadDensity>>(
        find.byType(RadioGroup<FamilyThreadDensity>),
      )
      .groupValue!;
}
