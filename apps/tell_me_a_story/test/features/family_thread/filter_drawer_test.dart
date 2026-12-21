import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:tell_me_a_story/core/theme/album_theme.dart';
import 'package:tell_me_a_story/data/families_api.dart';
import 'package:tell_me_a_story/data/family_selection.dart';
import 'package:tell_me_a_story/data/stories_api.dart';
import 'package:tell_me_a_story/features/family_thread/family_thread_page.dart';
import 'package:tell_me_a_story/features/family_thread/filter_button.dart';

import '../../support/family_thread_surface.dart';
import '../../support/quiet_gateways.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);
  tearDown(FamilySelection.clear);

  for (final width in [899.0, 390.0]) {
    testWidgets(
      'drawer footer at ${width.toInt()}px has Clear filters left and Show stories stadium right',
      (tester) async {
        await _openDrawer(tester, Size(width, 844), _handful());

        final drawer = find.byKey(const Key('filter-drawer'));
        final clear = find.descendant(
          of: drawer,
          matching: find.widgetWithText(TextButton, 'Clear filters'),
        );
        final show = find.descendant(
          of: drawer,
          matching: find.widgetWithText(FilledButton, 'Show 5 stories'),
        );
        expect(clear, findsOneWidget);
        expect(show, findsOneWidget);
        expect(tester.getRect(clear).left, lessThan(tester.getRect(show).left));

        final button = tester.widget<FilledButton>(show);
        expect(button.style?.backgroundColor?.resolve({}), albumTerracotta);
        expect(button.style?.foregroundColor?.resolve({}), albumWhite);
        expect(button.style?.shape?.resolve({}), isA<StadiumBorder>());
      },
    );
  }

  testWidgets('drawer open omits Clear filters from the ListView body', (
    tester,
  ) async {
    await _openDrawer(tester, const Size(390, 844), _handful());

    expect(
      find.descendant(
        of: find.descendant(
          of: find.byKey(const Key('filter-drawer')),
          matching: find.byType(ListView),
        ),
        matching: find.text('Clear filters'),
      ),
      findsNothing,
    );
    expect(find.text('Clear filters'), findsOneWidget);
  });

  testWidgets('desktop sidebar at 900 keeps Clear filters in the panel body', (
    tester,
  ) async {
    _size(tester, const Size(900, 844));
    await tester.pumpWidget(_host(_handful()));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('filter-panel')), findsOneWidget);
    expect(
      find.descendant(
        of: find.descendant(
          of: find.byKey(const Key('filter-panel')),
          matching: find.byType(ListView),
        ),
        matching: find.text('Clear filters'),
      ),
      findsOneWidget,
    );
    expect(find.byType(FilledButton), findsNothing);
  });

  testWidgets('drawer close control is 44 by 44', (tester) async {
    await _openDrawer(tester, const Size(390, 844), _handful());

    expect(tester.getSize(find.byTooltip('Close filters')), const Size(44, 44));
  });

  testWidgets('drawer header at 390 is Filters, count, then 44 close', (
    tester,
  ) async {
    await _openDrawer(tester, const Size(390, 844), _handful());

    final drawer = find.byKey(const Key('filter-drawer'));
    final title = find.descendant(of: drawer, matching: find.text('Filters'));
    final count = find.descendant(
      of: drawer,
      matching: find.text('5 of 5 stories'),
    );
    final close = find.byTooltip('Close filters');
    expect(title, findsOneWidget);
    expect(count, findsOneWidget);
    expect(close, findsOneWidget);

    final titleRect = tester.getRect(title);
    final countRect = tester.getRect(count);
    final closeRect = tester.getRect(close);
    expect(countRect.top, greaterThanOrEqualTo(titleRect.bottom));
    expect(closeRect.left, greaterThan(titleRect.right));
    expect(closeRect.size, const Size(44, 44));

    final countText = tester.widget<Text>(count);
    expect(countText.style?.fontSize, 13);
    expect(countText.style?.fontWeight, FontWeight.w400);
    expect(countText.style?.color, albumInkDim);
  });

  testWidgets('drawer footer Clear filters empties active filters', (
    tester,
  ) async {
    await _openDrawer(tester, const Size(390, 844), _handful());

    await tester.enterText(find.byType(TextField), 'Picnic');
    await tester.pumpAndSettle();
    expect(find.text('1 of 5 stories'), findsOneWidget);

    await tester.tap(
      find.descendant(
        of: find.byKey(const Key('filter-drawer')),
        matching: find.widgetWithText(TextButton, 'Clear filters'),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      tester.widget<TextField>(find.byType(TextField)).controller?.text,
      isEmpty,
    );
    expect(find.text('5 of 5 stories'), findsOneWidget);
    expect(find.byKey(const Key('filter-drawer')), findsOneWidget);
  });

  testWidgets('drawer footer uses Show 1 story singular', (tester) async {
    await _openDrawer(tester, const Size(390, 844), [
      _story('only', 1975, 'Only'),
    ]);

    expect(find.widgetWithText(FilledButton, 'Show 1 story'), findsOneWidget);
    expect(find.text('Show 1 stories'), findsNothing);
  });

  testWidgets(
    '200 percent text at 390 with drawer open keeps close, footer, and count',
    (tester) async {
      _size(tester, const Size(390, 844));
      await tester.pumpWidget(
        _host(_handful(), textScaler: const TextScaler.linear(2)),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
      await tester.pumpAndSettle();

      await tester.tap(find.byType(FilterButton));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      expect(
        tester.getSize(find.byTooltip('Close filters')),
        const Size(44, 44),
      );
      expect(find.text('5 of 5 stories'), findsOneWidget);
      expect(
        find.widgetWithText(TextButton, 'Clear filters').hitTestable(),
        findsOneWidget,
      );
      expect(
        find.widgetWithText(FilledButton, 'Show 5 stories').hitTestable(),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );
}

Future<void> _openDrawer(
  WidgetTester tester,
  Size size,
  List<Story> stories,
) async {
  _size(tester, size);
  await tester.pumpWidget(_host(stories));
  await tester.pumpAndSettle();
  await tester.tap(find.byType(FilterButton));
  await tester.pumpAndSettle();
  expect(find.byKey(const Key('filter-drawer')), findsOneWidget);
}

void _size(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Widget _host(
  List<Story> stories, {
  TextScaler textScaler = TextScaler.noScaling,
}) {
  return MaterialApp(
    theme: albumTheme(),
    builder: (context, child) {
      final data = MediaQuery.of(context);
      return MediaQuery(
        data: data.copyWith(textScaler: textScaler),
        child: child ?? const SizedBox.shrink(),
      );
    },
    home: FamilyThreadPage(
      storiesApi: ThreadStories(stories),
      familiesApi: TestFamilies([
        MemberFamily(id: 'fam-1', name: 'Ada', createdAt: DateTime.utc(2020)),
      ]),
      currentUserId: () => 'user-1',
      live: FakeTimelineLive(),
    ),
  );
}

List<Story> _handful() {
  return [
    _story(
      'p1',
      1990,
      'Picnic',
      people: [_person('ada', 'Ada')],
      placeId: 'farm',
      placeLabel: 'Farm',
    ),
    _story(
      'p2',
      1991,
      'Barn',
      people: [_person('ben', 'Ben')],
      placeId: 'farm',
      placeLabel: 'Farm',
    ),
    _story(
      'p3',
      1992,
      'Market',
      people: [_person('ada', 'Ada')],
      placeId: 'town',
      placeLabel: 'Town',
    ),
    _story(
      'p4',
      1980,
      'Creek',
      people: [_person('cy', 'Cy')],
      placeId: 'town',
      placeLabel: 'Town',
    ),
    _story('p5', 2004, 'Alone'),
  ];
}

Story _story(
  String id,
  int year,
  String title, {
  List<({String id, String name})> people = const [],
  String? placeId,
  String? placeLabel,
}) {
  return Story(
    id: id,
    familyId: 'fam-1',
    authorId: 'author',
    status: StoryStatus.published,
    timeframeStart: DateTime.utc(year, 6, 1),
    datePrecision: StoryDatePrecision.year,
    title: title,
    placeId: placeId,
    placeLabel: placeLabel,
    personIds: [for (final person in people) person.id],
    people: people,
  );
}

({String id, String name}) _person(String id, String name) =>
    (id: id, name: name);
