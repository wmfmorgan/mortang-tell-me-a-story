import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:tell_me_a_story/core/theme/album_theme.dart';
import 'package:tell_me_a_story/data/families_api.dart';
import 'package:tell_me_a_story/data/family_selection.dart';
import 'package:tell_me_a_story/data/stories_api.dart';
import 'package:tell_me_a_story/features/family_thread/density_control.dart';
import 'package:tell_me_a_story/features/family_thread/family_thread_page.dart';
import 'package:tell_me_a_story/features/family_thread/filter_button.dart';
import 'package:tell_me_a_story/features/family_thread/thread_filter.dart';

import '../../support/family_thread_surface.dart';
import '../../support/quiet_gateways.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);
  tearDown(FamilySelection.clear);

  testWidgets('1280 sidebar open puts count under Filters and pills right', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    _size(tester, const Size(1280, 1024));
    await tester.pumpWidget(_host(_stories()));
    await tester.pumpAndSettle();

    final toolbar = tester.getRect(find.byKey(const Key('thread-toolbar')));
    expect(toolbar.height, 64);
    expect(
      find.descendant(
        of: find.byKey(const Key('thread-toolbar')),
        matching: find.text('1 of 1 story'),
      ),
      findsNothing,
    );

    final panel = find.byKey(const Key('filter-panel'));
    final heading = tester.getRect(
      find.descendant(of: panel, matching: find.text('Filters')),
    );
    final count = tester.getRect(
      find.descendant(of: panel, matching: find.text('1 of 1 story')),
    );
    expect(count.top, greaterThanOrEqualTo(heading.bottom));
    _expectCountStyle(
      tester,
      find.descendant(of: panel, matching: find.text('1 of 1 story')),
    );

    final filters = tester.getRect(find.byType(FilterButton));
    final density = tester.getRect(find.byType(DensityControl));
    expect(filters.left, greaterThan(toolbar.center.dx));
    expect(density.left - filters.right, closeTo(8, 1));
    expect(toolbar.right - density.right, closeTo(24, 1.5));
    expect(filters.center.dy, closeTo(toolbar.center.dy, 1.5));
    expect(
      tester.getSemantics(find.byType(FilterButton)),
      isSemantics(isExpanded: true),
    );
    handle.dispose();
  });

  testWidgets('1280 sidebar closed shows 13pt count on the left', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    _size(tester, const Size(1280, 1024));
    await tester.pumpWidget(_host(_stories()));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(FilterButton));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('filter-panel')), findsNothing);
    final toolbar = tester.getRect(find.byKey(const Key('thread-toolbar')));
    final count = find.descendant(
      of: find.byKey(const Key('thread-toolbar')),
      matching: find.text('1 of 1 story'),
    );
    expect(count, findsOneWidget);
    _expectCountStyle(tester, count);
    expect(tester.getRect(count).left - toolbar.left, closeTo(24, 1.5));
    expect(
      tester.getSemantics(find.byType(FilterButton)),
      isSemantics(isExpanded: false),
    );
    handle.dispose();
  });

  testWidgets('800 wide uses 64 toolbar, 24 insets, count left, pills right', (
    tester,
  ) async {
    _size(tester, const Size(800, 800));
    await tester.pumpWidget(_host(_stories()));
    await tester.pumpAndSettle();

    final toolbar = tester.getRect(find.byKey(const Key('thread-toolbar')));
    expect(toolbar.height, 64);
    final count = find.descendant(
      of: find.byKey(const Key('thread-toolbar')),
      matching: find.text('1 of 1 story'),
    );
    expect(count, findsOneWidget);
    expect(tester.getRect(count).left - toolbar.left, closeTo(24, 1.5));
    final filters = tester.getRect(find.byType(FilterButton));
    final density = tester.getRect(find.byType(DensityControl));
    expect(density.left - filters.right, closeTo(8, 1));
    expect(toolbar.right - density.right, closeTo(24, 1.5));
    expect(find.byKey(const Key('filter-drawer')), findsNothing);
  });

  testWidgets('620 window keeps the wide toolbar despite the scrubber column', (
    tester,
  ) async {
    _size(tester, const Size(620, 800));
    await tester.pumpWidget(_host(_stories()));
    await tester.pumpAndSettle();

    final toolbar = tester.getRect(find.byKey(const Key('thread-toolbar')));
    expect(toolbar.height, 64);
    expect(
      find.descendant(
        of: find.byKey(const Key('thread-toolbar')),
        matching: find.text('1 of 1 story'),
      ),
      findsOneWidget,
    );
    final count = tester.getRect(
      find.descendant(
        of: find.byKey(const Key('thread-toolbar')),
        matching: find.text('1 of 1 story'),
      ),
    );
    expect(count.left - toolbar.left, closeTo(24, 1.5));
    final filters = tester.getRect(find.byType(FilterButton));
    final density = tester.getRect(find.byType(DensityControl));
    expect(filters.left, greaterThanOrEqualTo(count.right));
    expect(density.left - filters.right, closeTo(8, 1));
  });

  testWidgets('390 phone toolbar is 56 tall with 16 insets', (tester) async {
    _size(tester, const Size(390, 844));
    await tester.pumpWidget(_host(_stories()));
    await tester.pumpAndSettle();

    final toolbar = tester.getRect(find.byKey(const Key('thread-toolbar')));
    final filters = tester.getRect(find.byType(FilterButton));
    final density = tester.getRect(find.byType(DensityControl));
    final leftInset = filters.left - toolbar.left;
    final rightInset = toolbar.right - density.right;
    expect(leftInset, closeTo(rightInset, 1.5));
    expect(leftInset, greaterThanOrEqualTo(16));
    expect(
      find.descendant(
        of: find.byKey(const Key('thread-toolbar')),
        matching: find.text('1 of 1 story'),
      ),
      findsNothing,
    );

    expect(density.center.dy, closeTo(filters.center.dy, 1.5));
    expect(density.left - filters.right, greaterThanOrEqualTo(8));
    expect(find.byType(Radio), findsNothing);
  });

  testWidgets('390 at 200 percent text wraps density onto a full-width row', (
    tester,
  ) async {
    _size(tester, const Size(390, 844));
    await tester.pumpWidget(
      _host(_stories(), textScaler: const TextScaler.linear(2)),
    );
    await tester.pumpAndSettle();

    final filters = tester.getRect(find.byType(FilterButton));
    final density = tester.getRect(find.byType(DensityControl));
    expect(density.top, greaterThanOrEqualTo(filters.bottom));
    expect(
      tester.getRect(find.byKey(const Key('toolbar-density-slot'))).left,
      closeTo(16, 1.5),
    );
    expect(filters.left, closeTo(16, 1.5));
    expect(tester.takeException(), isNull);
  });

  testWidgets('thread content is clipped below toolbar and filter pills', (
    tester,
  ) async {
    _size(tester, const Size(390, 844));
    await tester.pumpWidget(
      _host(_stories(), filter: const ThreadFilter(personIds: {'ada'})),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('thread-viewport')), findsOneWidget);
    final viewport = tester.getRect(find.byKey(const Key('thread-viewport')));
    final toolbar = tester.getRect(find.byKey(const Key('thread-toolbar')));
    final pill = tester.getRect(find.bySemanticsLabel('Remove filter: Ada'));
    expect(viewport.top, greaterThanOrEqualTo(pill.bottom - 0.5));
    expect(viewport.top, greaterThanOrEqualTo(toolbar.bottom - 0.5));

    final clip = find.ancestor(
      of: find.byKey(const Key('family-thread-loaded')),
      matching: find.byKey(const Key('thread-viewport')),
    );
    expect(clip, findsOneWidget);
    expect(
      tester.widget<ClipRect>(find.byKey(const Key('thread-viewport'))).clipper,
      isNull,
    );
  });

  testWidgets('active filter pills stay in a row under the toolbar', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    _size(tester, const Size(800, 800));
    await tester.pumpWidget(
      _host(_stories(), filter: const ThreadFilter(personIds: {'ada'})),
    );
    await tester.pumpAndSettle();

    final toolbar = tester.getRect(find.byKey(const Key('thread-toolbar')));
    final pill = tester.getRect(find.bySemanticsLabel('Remove filter: Ada'));
    expect(pill.top, greaterThanOrEqualTo(toolbar.bottom));
    expect(find.text('Clear filters'), findsOneWidget);
    handle.dispose();
  });
}

void _size(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void _expectCountStyle(WidgetTester tester, Finder finder) {
  final label = tester.widget<Text>(finder);
  expect(label.style?.fontSize, 13);
  expect(label.style?.fontWeight, FontWeight.w400);
  expect(label.style?.color, albumInkDim);
}

Widget _host(
  List<Story> stories, {
  ThreadFilter filter = ThreadFilter.cleared,
  TextScaler textScaler = TextScaler.noScaling,
}) {
  return MaterialApp(
    theme: albumTheme(),
    builder: (context, child) {
      return MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: textScaler),
        child: child ?? const SizedBox.shrink(),
      );
    },
    home: FamilyThreadPage(
      storiesApi: ThreadStories(stories),
      familiesApi: TestFamilies([
        MemberFamily(id: 'fam-1', name: 'Ada', createdAt: DateTime.utc(2020)),
      ]),
      currentUserId: () => 'user-1',
      initialFilter: filter,
      live: FakeTimelineLive(),
    ),
  );
}

List<Story> _stories() {
  return [
    Story(
      id: 'only',
      familyId: 'fam-1',
      authorId: 'author',
      status: StoryStatus.published,
      timeframeStart: DateTime.utc(1975, 6, 1),
      datePrecision: StoryDatePrecision.year,
      title: 'Only',
      personIds: const ['ada'],
      people: const [(id: 'ada', name: 'Ada')],
    ),
  ];
}
