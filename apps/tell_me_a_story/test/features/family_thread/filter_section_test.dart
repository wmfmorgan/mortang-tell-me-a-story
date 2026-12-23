import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart' show SemanticsAction;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:tell_me_a_story/core/theme/album_theme.dart';
import 'package:tell_me_a_story/data/families_api.dart';
import 'package:tell_me_a_story/data/family_selection.dart';
import 'package:tell_me_a_story/data/family_thread_density.dart';
import 'package:tell_me_a_story/data/family_thread_open_state.dart';
import 'package:tell_me_a_story/data/family_thread_open_state_store.dart';
import 'package:tell_me_a_story/data/stories_api.dart';
import 'package:tell_me_a_story/features/family_thread/density_control.dart';
import 'package:tell_me_a_story/features/family_thread/family_thread_page.dart';
import 'package:tell_me_a_story/features/family_thread/filter_button.dart';
import 'package:tell_me_a_story/features/family_thread/jump_to_year_button.dart';
import 'package:tell_me_a_story/features/family_thread/thread_filter.dart';
import 'package:tell_me_a_story/features/family_thread/thread_view.dart';
import 'package:tell_me_a_story/features/family_thread/year_chip.dart';

import '../../support/family_thread_surface.dart';
import '../../support/quiet_gateways.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);
  tearDown(FamilySelection.clear);

  testWidgets('1280 open section has no Filters pill and a 64 toolbar', (
    tester,
  ) async {
    await _pump(tester, const Size(1280, 1024), _oneStory());
    expect(find.byType(FilterButton), findsNothing);
    final toolbar = tester.getRect(find.byKey(const Key('thread-toolbar')));
    expect(toolbar.height, 64);
    final density = tester.getRect(find.byType(DensityControl));
    expect(toolbar.right - density.right, closeTo(24, 1.5));
    expect(tester.getSize(find.byKey(const Key('filter-panel'))).width, 280);
  });

  testWidgets('open arrow is 44 with 24pt albumInk chevron_left at 6 and 12', (
    tester,
  ) async {
    await _pump(tester, const Size(1280, 1024), _oneStory());
    _expectArrow(tester, icon: Icons.chevron_left);
    final section = tester.getRect(find.byKey(const Key('filter-panel')));
    final title = tester.getRect(
      find.descendant(
        of: find.byKey(const Key('filter-panel')),
        matching: find.text('Filters'),
      ),
    );
    final arrow = tester.getRect(find.byKey(const Key('filter-section-arrow')));
    expect(title.left - arrow.right, closeTo(8, 1.5));
    final count = tester.getRect(
      find.descendant(
        of: find.byKey(const Key('filter-panel')),
        matching: find.text('1 of 1 story'),
      ),
    );
    expect(count.top, greaterThanOrEqualTo(title.bottom));
    final header = tester.getRect(
      find.byKey(const Key('filter-section-header')),
    );
    expect(header.height, closeTo(64, 1));
    final search = tester.getRect(find.byType(TextField));
    expect(search.top - section.top, closeTo(64, 2));
    expect(search.left - section.left, closeTo(16, 1.5));
  });

  testWidgets('collapsed strip is 56 wide with only chevron_right', (
    tester,
  ) async {
    await _pump(tester, const Size(1280, 1024), _oneStory());
    await tester.tap(find.byKey(const Key('filter-section-arrow')));
    await tester.pump();
    final section = find.byKey(const Key('filter-panel'));
    expect(tester.getSize(section).width, 56);
    _expectArrow(tester, icon: Icons.chevron_right);
    expect(
      find.descendant(of: section, matching: find.text('Filters')),
      findsNothing,
    );
    expect(
      find.descendant(of: section, matching: find.text('1 of 1 story')),
      findsNothing,
    );
    expect(
      find.descendant(of: section, matching: find.byType(TextField)),
      findsNothing,
    );
    final box = tester.widget<DecoratedBox>(
      find.descendant(of: section, matching: find.byType(DecoratedBox)).first,
    );
    final decoration = box.decoration as BoxDecoration;
    expect(decoration.color, albumParchment);
    final border = decoration.border! as Border;
    expect(border.right.color, albumPillBorder);
    expect(border.right.width, 1);
  });

  testWidgets('collapsed unfiltered count is N of N at 24pt, no chips row', (
    tester,
  ) async {
    await _pump(tester, const Size(1280, 1024), _twoDecades());
    await tester.tap(find.byKey(const Key('filter-section-arrow')));
    await tester.pump();
    final toolbar = tester.getRect(find.byKey(const Key('thread-toolbar')));
    final count = find.descendant(
      of: find.byKey(const Key('thread-toolbar')),
      matching: find.text('2 of 2 stories'),
    );
    expect(count, findsOneWidget);
    expect(tester.getRect(count).left - toolbar.left, closeTo(24, 1.5));
    expect(find.text('Clear filters'), findsNothing);
  });

  testWidgets('collapsed one story count stays 1 of 1 story', (tester) async {
    await _pump(tester, const Size(1280, 1024), _oneStory());
    await tester.tap(find.byKey(const Key('filter-section-arrow')));
    await tester.pump();
    expect(
      find.descendant(
        of: find.byKey(const Key('thread-toolbar')),
        matching: find.text('1 of 1 story'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('collapsed active filters keep chips and Clear filters', (
    tester,
  ) async {
    await _pump(
      tester,
      const Size(1280, 1024),
      _chipStories(),
      filter: const ThreadFilter(personIds: {'ada'}),
    );
    final handle = tester.ensureSemantics();
    await tester.tap(find.byKey(const Key('filter-section-arrow')));
    await tester.pump();
    final toolbar = tester.getRect(find.byKey(const Key('thread-toolbar')));
    expect(
      find.descendant(
        of: find.byKey(const Key('thread-toolbar')),
        matching: find.textContaining(' of '),
      ),
      findsOneWidget,
    );
    final pill = tester.getRect(
      find.bySemanticsLabel('Remove filter: Alexandra'),
    );
    expect(pill.top, greaterThanOrEqualTo(toolbar.bottom));
    expect(find.text('Clear filters'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('fresh open is expanded and store writes omit panel state', (
    tester,
  ) async {
    final store = _MemoryStore();
    await _pump(tester, const Size(1280, 1024), _oneStory(), store: store);
    expect(tester.getSize(find.byKey(const Key('filter-panel'))).width, 280);
    expect(find.byIcon(Icons.chevron_left), findsOneWidget);
    await tester.tap(find.byKey(const Key('filter-section-arrow')));
    await tester.pump();
    expect(tester.getSize(find.byKey(const Key('filter-panel'))).width, 56);
    _size(tester, const Size(1280, 1024));
    await tester.pumpWidget(
      _host(_oneStory(), store: store, pageKey: const ValueKey('fresh-page')),
    );
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byKey(const Key('filter-panel'))).width, 280);
    await tester.tap(find.byKey(const Key('density-segment-Days')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(store.writes, isNotEmpty);
    expect(store.writes.last.state.encode(), contains('storyId'));
    expect(store.writes.last.state.encode(), isNot(contains('panel')));
    expect(store.writes.last.state.encode(), isNot(contains('collapsed')));
  });

  testWidgets('toggle is instant and focus stays on the arrow', (tester) async {
    final handle = tester.ensureSemantics();
    await _pump(tester, const Size(1280, 1024), _oneStory());
    final arrowFocus = _arrowFocusNode(tester);
    arrowFocus.requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(tester.getSize(find.byKey(const Key('filter-panel'))).width, 56);
    expect(find.byType(AnimatedSize), findsNothing);
    expect(arrowFocus.hasPrimaryFocus, isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(tester.getSize(find.byKey(const Key('filter-panel'))).width, 280);
    expect(arrowFocus.hasPrimaryFocus, isTrue);
    handle.dispose();
  });

  testWidgets('Back from a story keeps the collapsed section', (tester) async {
    _size(tester, const Size(1280, 1024));
    await tester.pumpWidget(_routerHost(_chipStories()));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('filter-section-arrow')));
    await tester.pump();
    expect(tester.getSize(find.byKey(const Key('filter-panel'))).width, 56);
    await tester.tap(find.text('Open story'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('reader-back')));
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byKey(const Key('filter-panel'))).width, 56);
    expect(find.byIcon(Icons.chevron_right), findsOneWidget);
  });

  testWidgets('resize across 900 keeps the collapsed live state', (
    tester,
  ) async {
    await _pump(tester, const Size(1280, 1024), _oneStory());
    await tester.tap(find.byKey(const Key('filter-section-arrow')));
    await tester.pump();
    _size(tester, const Size(899, 1024));
    await tester.pumpAndSettle();
    expect(find.byType(FilterButton), findsOneWidget);
    expect(find.byKey(const Key('filter-panel')), findsNothing);
    _size(tester, const Size(900, 1024));
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byKey(const Key('filter-panel'))).width, 56);
    expect(find.byType(FilterButton), findsNothing);
  });

  testWidgets('arrow semantics are Collapse or Expand with no tooltip', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await _pump(tester, const Size(1280, 1024), _oneStory());
    expect(
      tester.getSemantics(find.byKey(const Key('filter-section-arrow'))),
      isSemantics(
        isButton: true,
        isExpanded: true,
        isFocusable: true,
        hasTapAction: true,
        label: 'Collapse filters',
      ),
    );
    expect(find.bySemanticsLabel('Collapse filters'), findsOneWidget);
    expect(find.byTooltip('Collapse filters'), findsNothing);
    expect(find.byTooltip('Expand filters'), findsNothing);
    _performSemanticsTap(tester);
    await tester.pump();
    expect(tester.getSize(find.byKey(const Key('filter-panel'))).width, 56);
    expect(
      tester.getSemantics(find.byKey(const Key('filter-section-arrow'))),
      isSemantics(
        isButton: true,
        isExpanded: false,
        isFocusable: true,
        hasTapAction: true,
        label: 'Expand filters',
      ),
    );
    expect(find.bySemanticsLabel('Expand filters'), findsOneWidget);
    _performSemanticsTap(tester);
    await tester.pump();
    expect(tester.getSize(find.byKey(const Key('filter-panel'))).width, 280);
    handle.dispose();
  });

  testWidgets('focused arrow draws the 2px terracotta ring', (tester) async {
    await _pump(tester, const Size(1280, 1024), _oneStory());
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pump();
    final arrow = find.byKey(const Key('filter-section-arrow'));
    var ringBox = tester.widget<DecoratedBox>(
      find.byKey(const Key('filter-section-arrow-ring')),
    );
    var side =
        ((ringBox.decoration as ShapeDecoration).shape as StadiumBorder).side;
    expect(side.color, albumBackdropClear);
    _arrowFocusNode(tester).requestFocus();
    await tester.pump();
    final arrowRect = tester.getRect(arrow);
    final ring = tester.getRect(
      find.byKey(const Key('filter-section-arrow-ring')),
    );
    expect(arrowRect.left - ring.left, closeTo(4, 0.5));
    expect(arrowRect.top - ring.top, closeTo(4, 0.5));
    ringBox = tester.widget<DecoratedBox>(
      find.byKey(const Key('filter-section-arrow-ring')),
    );
    side =
        ((ringBox.decoration as ShapeDecoration).shape as StadiumBorder).side;
    expect(side.width, 2);
    expect(side.color, albumTerracotta);
  });

  testWidgets('200 percent text grows the header and keeps the arrow put', (
    tester,
  ) async {
    await _pump(
      tester,
      const Size(1280, 1024),
      _oneStory(),
      textScaler: const TextScaler.linear(2),
    );
    final header = tester.getRect(
      find.byKey(const Key('filter-section-header')),
    );
    expect(header.height, greaterThan(64));
    _expectArrow(tester, icon: Icons.chevron_left);
    final arrow = tester.getRect(find.byKey(const Key('filter-section-arrow')));
    final title = tester.getRect(
      find.descendant(
        of: find.byKey(const Key('filter-panel')),
        matching: find.text('Filters'),
      ),
    );
    final count = tester.getRect(
      find.descendant(
        of: find.byKey(const Key('filter-panel')),
        matching: find.text('1 of 1 story'),
      ),
    );
    expect(title.left, greaterThanOrEqualTo(arrow.right));
    expect(count.left, greaterThanOrEqualTo(arrow.right));
    expect(tester.takeException(), isNull);
  });

  testWidgets('900 uses the sidebar arrow and 899 keeps the Filters pill', (
    tester,
  ) async {
    await _pump(tester, const Size(900, 800), _oneStory());
    expect(find.byKey(const Key('filter-panel')), findsOneWidget);
    expect(find.byKey(const Key('filter-section-arrow')), findsOneWidget);
    expect(find.byType(FilterButton), findsNothing);
    _size(tester, const Size(899, 800));
    await tester.pumpAndSettle();
    expect(find.byType(FilterButton), findsOneWidget);
    expect(find.byKey(const Key('filter-section-arrow')), findsNothing);
    await tester.tap(find.byType(FilterButton));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('filter-drawer')), findsOneWidget);
  });

  testWidgets('Days 900 collapsed uses single-side layout', (tester) async {
    await _pumpDays(tester, 900);
    await tester.tap(find.byKey(const Key('filter-section-arrow')));
    await tester.pumpAndSettle();
    _expectDaysThread(tester, window: 900, collapsed: true, singleSide: true);
  });

  testWidgets('Days 1055 collapsed uses single-side layout', (tester) async {
    await _pumpDays(tester, 1055);
    await tester.tap(find.byKey(const Key('filter-section-arrow')));
    await tester.pumpAndSettle();
    _expectDaysThread(tester, window: 1055, collapsed: true, singleSide: true);
  });

  testWidgets('Days 1056 collapsed uses alternating layout', (tester) async {
    await _pumpDays(tester, 1056);
    await tester.tap(find.byKey(const Key('filter-section-arrow')));
    await tester.pumpAndSettle();
    _expectDaysThread(tester, window: 1056, collapsed: true, singleSide: false);
  });

  testWidgets('Days 1280 open uses alternating layout', (tester) async {
    await _pumpDays(tester, 1280);
    _expectDaysThread(
      tester,
      window: 1280,
      collapsed: false,
      singleSide: false,
    );
  });

  testWidgets('1280 tab order walks the open section then the thread', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await _pump(tester, const Size(1280, 1024), _chipStories());
    _expectChipRows(tester, _peopleNames);
    _expectChipRows(tester, _placeNames);
    expect(find.byType(RangeSlider), findsOneWidget);

    Focus.of(tester.element(find.byKey(const Key('density-segment-Years'))))
        .requestFocus();
    await tester.pump();
    await _tab(tester);
    expect(
      tester
          .widget<JumpToYearButton>(find.byType(JumpToYearButton))
          .focusNode
          .hasFocus,
      isTrue,
    );
    await _tab(tester);
    _expectArrowFocus(tester, label: 'Collapse filters', expanded: true);
    await _tab(tester);
    expect(_searchFieldFocused(tester), isTrue);
    await _tabChips(tester, _peopleNames);
    await _tabChips(tester, _placeNames);
    await _tab(tester);
    final startHandle = FocusManager.instance.primaryFocus;
    expect(_focusUnderRangeSlider(tester), isTrue);
    await _tab(tester);
    expect(FocusManager.instance.primaryFocus, isNot(startHandle));
    expect(_focusUnderRangeSlider(tester), isTrue);
    final clear = find.descendant(
      of: find.byKey(const Key('filter-panel')),
      matching: find.text('Clear filters'),
    );
    await _tab(tester);
    expect(Focus.of(tester.element(clear)).hasPrimaryFocus, isTrue);
    await _tab(tester);
    expect(
      FocusManager.instance.primaryFocus?.context
          ?.findAncestorWidgetOfExactType<ThreadView>(),
      isNotNull,
    );
    handle.dispose();
  });

  testWidgets('1280 collapsed tab order goes from the arrow to the thread', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await _pump(tester, const Size(1280, 1024), _chipStories());
    await tester.tap(find.byKey(const Key('filter-section-arrow')));
    await tester.pump();
    Focus.of(tester.element(find.byKey(const Key('density-segment-Years'))))
        .requestFocus();
    await tester.pump();
    await _tab(tester);
    expect(
      tester
          .widget<JumpToYearButton>(find.byType(JumpToYearButton))
          .focusNode
          .hasFocus,
      isTrue,
    );
    await _tab(tester);
    _expectArrowFocus(tester, label: 'Expand filters', expanded: false);
    await _tab(tester);
    expect(
      FocusManager.instance.primaryFocus?.context
          ?.findAncestorWidgetOfExactType<ThreadView>(),
      isNotNull,
    );
    handle.dispose();
  });

  testWidgets('1280 chips start 24 from thread area left open and collapsed', (
    tester,
  ) async {
    await _pump(
      tester,
      const Size(1280, 1024),
      _chipStories(),
      filter: const ThreadFilter(personIds: {'ada'}),
    );
    _expectFirstChipInset(tester, inset: 24);
    await tester.tap(find.byKey(const Key('filter-section-arrow')));
    await tester.pump();
    _expectFirstChipInset(tester, inset: 24);
  });

  testWidgets('390 chip row keeps 8pt inset from the column edge', (
    tester,
  ) async {
    await _pump(
      tester,
      const Size(390, 800),
      _chipStories(),
      filter: const ThreadFilter(personIds: {'ada'}),
    );
    final column = tester.getRect(find.byKey(const Key('thread-toolbar')));
    final chip = tester.getRect(_firstActivePill(tester));
    expect(chip.left - column.left, closeTo(8, 1.5));
  });
}

const _peopleNames = [
  'Alexandra',
  'Benjamin',
  'Cassandra',
  'Dominique',
  'Evangeline',
];
const _placeNames = [
  'Creekbed',
  'Farmstead',
  'Hillside',
  'Millpond',
  'Township',
];

Future<void> _pump(
  WidgetTester tester,
  Size size,
  List<Story> stories, {
  ThreadFilter filter = ThreadFilter.cleared,
  FamilyThreadOpenStateStore? store,
  FamilyThreadDensity? density,
  TextScaler textScaler = TextScaler.noScaling,
}) async {
  _size(tester, size);
  await tester.pumpWidget(
    _host(
      stories,
      filter: filter,
      store: store,
      density: density,
      textScaler: textScaler,
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _pumpDays(WidgetTester tester, double width) {
  return _pump(
    tester,
    Size(width, 900),
    _chipStories(),
    density: FamilyThreadDensity.read,
  );
}

void _expectArrow(WidgetTester tester, {required IconData icon}) {
  final arrow = find.byKey(const Key('filter-section-arrow'));
  expect(tester.getSize(arrow), const Size(44, 44));
  final glyph = tester.widget<Icon>(
    find.descendant(of: arrow, matching: find.byType(Icon)),
  );
  expect(glyph.icon, icon);
  expect(glyph.size, 24);
  expect(glyph.color, albumInk);
  final section = tester.getRect(find.byKey(const Key('filter-panel')));
  final rect = tester.getRect(arrow);
  expect(rect.left - section.left, closeTo(6, 1));
  expect(rect.top - section.top, closeTo(12, 1));
}

void _expectDaysThread(
  WidgetTester tester, {
  required double window,
  required bool collapsed,
  required bool singleSide,
}) {
  final view = tester.getRect(find.byType(ThreadView));
  final filterWidth = collapsed ? 56.0 : 280.0;
  expect(view.width, closeTo(window - filterWidth - 56, 1));
  final chip = tester.getRect(find.byType(YearChip).first);
  if (singleSide) {
    expect(chip.center.dx, closeTo(view.left + 32, 8));
  } else {
    expect((chip.center.dx - view.center.dx).abs(), lessThan(28));
  }
}

void _expectChipRows(WidgetTester tester, List<String> names) {
  final tops = <double>{};
  for (final name in names) {
    tops.add(tester.getRect(_chip(name)).top);
  }
  expect(tops.length, greaterThanOrEqualTo(2), reason: names.join(','));
}

Future<void> _tabChips(WidgetTester tester, List<String> names) async {
  final ordered = [...names]
    ..sort((a, b) {
      final ar = tester.getRect(_chip(a));
      final br = tester.getRect(_chip(b));
      final byTop = ar.top.compareTo(br.top);
      return byTop != 0 ? byTop : ar.left.compareTo(br.left);
    });
  for (final name in ordered) {
    await _tab(tester);
    expect(_filterChoiceFocused(tester, name), isTrue, reason: name);
  }
}

Finder _chip(String name) {
  return find.descendant(
    of: find.byKey(const Key('filter-panel')),
    matching: find.text(name),
  );
}

Future<void> _tab(WidgetTester tester) async {
  await tester.sendKeyEvent(LogicalKeyboardKey.tab);
  await tester.pump();
}

void _performSemanticsTap(WidgetTester tester) {
  final node = tester.getSemantics(
    find.byKey(const Key('filter-section-arrow')),
  );
  node.owner!.performAction(node.id, SemanticsAction.tap);
}

void _expectArrowFocus(
  WidgetTester tester, {
  required String label,
  required bool expanded,
}) {
  final arrow = find.byKey(const Key('filter-section-arrow'));
  expect(_arrowFocusNode(tester).hasPrimaryFocus, isTrue);
  expect(
    tester.getSemantics(arrow),
    isSemantics(label: label, isExpanded: expanded, isButton: true),
  );
}

bool _focusUnderRangeSlider(WidgetTester tester) {
  final focus = FocusManager.instance.primaryFocus?.context;
  if (focus == null) return false;
  var hit = false;
  focus.visitAncestorElements((ancestor) {
    if (ancestor.widget is RangeSlider) {
      hit = true;
      return false;
    }
    return true;
  });
  return hit;
}

bool _searchFieldFocused(WidgetTester tester) {
  final focus = FocusManager.instance.primaryFocus?.context;
  if (focus == null) return false;
  return focus.findAncestorWidgetOfExactType<TextField>() != null &&
      find
          .descendant(
            of: find.byKey(const Key('filter-panel')),
            matching: find.byElementPredicate((element) => element == focus),
          )
          .evaluate()
          .isNotEmpty;
}

bool _filterChoiceFocused(WidgetTester tester, String name) {
  final focus = FocusManager.instance.primaryFocus?.context;
  if (focus == null) return false;
  for (final element in _chip(name).evaluate()) {
    if (element == focus) return true;
    var hit = false;
    focus.visitAncestorElements((ancestor) {
      if (ancestor == element) {
        hit = true;
        return false;
      }
      return true;
    });
    if (hit) return true;
    element.visitAncestorElements((ancestor) {
      if (ancestor == focus) {
        hit = true;
        return false;
      }
      return true;
    });
    if (hit) return true;
  }
  return false;
}

FocusNode _arrowFocusNode(WidgetTester tester) {
  return tester
      .widget<IconButton>(
        find.descendant(
          of: find.byKey(const Key('filter-section-arrow')),
          matching: find.byType(IconButton),
        ),
      )
      .focusNode!;
}

Finder _firstActivePill(WidgetTester tester) {
  final label = find.descendant(
    of: find.byKey(const Key('active-filter-pills')),
    matching: find.text('Alexandra'),
  );
  return find.ancestor(of: label, matching: find.byType(DecoratedBox));
}

void _expectFirstChipInset(WidgetTester tester, {required double inset}) {
  final threadArea = tester.getRect(find.byKey(const Key('thread-toolbar')));
  final pill = _firstActivePill(tester);
  expect(pill, findsOneWidget);
  final chip = tester.getRect(pill);
  expect(chip.left - threadArea.left, closeTo(inset, 1.5));
}

void _size(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Widget _host(
  List<Story> stories, {
  ThreadFilter filter = ThreadFilter.cleared,
  FamilyThreadOpenStateStore? store,
  FamilyThreadDensity? density,
  TextScaler textScaler = TextScaler.noScaling,
  Key? pageKey,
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
      key: pageKey,
      storiesApi: ThreadStories(stories),
      familiesApi: TestFamilies([
        MemberFamily(id: 'fam-1', name: 'Ada', createdAt: DateTime.utc(2020)),
      ]),
      currentUserId: () => 'user-1',
      openStateStore: store,
      initialFilter: filter,
      initialDensity: density,
      live: FakeTimelineLive(),
    ),
  );
}

Widget _routerHost(List<Story> stories) {
  return MaterialApp.router(
    theme: albumTheme(),
    routerConfig: GoRouter(
      initialLocation: '/',
      routes: [
        GoRoute(
          path: '/',
          builder: (context, state) => FamilyThreadPage(
            storiesApi: ThreadStories(stories),
            familiesApi: TestFamilies([
              MemberFamily(
                id: 'fam-1',
                name: 'Ada',
                createdAt: DateTime.utc(2020),
              ),
            ]),
            currentUserId: () => 'user-1',
            initialDensity: FamilyThreadDensity.read,
            live: FakeTimelineLive(),
          ),
        ),
        GoRoute(
          path: '/stories/:storyId',
          builder: (context, state) => Scaffold(
            body: TextButton(
              key: const Key('reader-back'),
              onPressed: () => context.pop(),
              child: const Text('Back'),
            ),
          ),
        ),
      ],
    ),
  );
}

class _MemoryStore extends FamilyThreadOpenStateStore {
  final writes = <({String familyId, FamilyThreadOpenState state})>[];

  @override
  Future<FamilyThreadOpenState?> read({required String familyId}) async => null;

  @override
  Future<void> write({
    required String familyId,
    required FamilyThreadOpenState state,
  }) async {
    writes.add((familyId: familyId, state: state));
  }
}

List<Story> _oneStory() => [_story('only', 1975, 'Only')];

List<Story> _twoDecades() {
  return [_story('a', 1984, 'Older'), _story('b', 2004, 'Newer')];
}

List<Story> _chipStories() {
  return [
    _story(
      's1',
      1984,
      'Picnic',
      people: [_person('ada', 'Alexandra')],
      placeId: 'farm',
      placeLabel: 'Farmstead',
    ),
    _story(
      's2',
      1988,
      'Barn',
      people: [_person('ben', 'Benjamin')],
      placeId: 'town',
      placeLabel: 'Township',
    ),
    _story(
      's3',
      1992,
      'Market',
      people: [_person('cy', 'Cassandra')],
      placeId: 'creek',
      placeLabel: 'Creekbed',
    ),
    _story(
      's4',
      2001,
      'Creek',
      people: [_person('dee', 'Dominique')],
      placeId: 'hill',
      placeLabel: 'Hillside',
    ),
    _story(
      's5',
      2004,
      'Mill',
      people: [_person('eve', 'Evangeline')],
      placeId: 'mill',
      placeLabel: 'Millpond',
    ),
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
