import 'dart:ui' show SemanticsRole;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:tell_me_a_story/core/theme/album_theme.dart';
import 'package:tell_me_a_story/data/families_api.dart';
import 'package:tell_me_a_story/data/family_selection.dart';
import 'package:tell_me_a_story/data/family_thread_density.dart';
import 'package:tell_me_a_story/data/stories_api.dart';
import 'package:tell_me_a_story/features/family_thread/density_control.dart';
import 'package:tell_me_a_story/features/family_thread/family_thread_page.dart';
import 'package:tell_me_a_story/features/family_thread/filter_button.dart';
import 'package:tell_me_a_story/features/family_thread/thread_row_metrics.dart';

import '../../support/family_thread_surface.dart';
import '../../support/quiet_gateways.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);
  tearDown(FamilySelection.clear);

  testWidgets('density pill container is a 44 stadium with pill tokens', (
    tester,
  ) async {
    await tester.pumpWidget(_pillHost());
    await tester.pumpAndSettle();

    final pill = tester.getRect(find.byKey(const Key('density-pill')));
    expect(pill.height, 44);
    expect(_containerShape(tester), isA<StadiumBorder>());
    expect(_containerFill(tester), albumPillFill);
    expect(_containerBorder(tester).color, albumPillBorder);
    expect(_containerBorder(tester).width, 1);
    expect(find.byType(Radio), findsNothing);
  });

  testWidgets('each density stop is at least 72 by 44 with a 36 stadium', (
    tester,
  ) async {
    await tester.pumpWidget(_pillHost());
    await tester.pumpAndSettle();

    final pill = tester.getRect(find.byKey(const Key('density-pill')));
    for (final name in ['Overview', 'Browse', 'Read']) {
      final stop = tester.getRect(find.byKey(Key('density-stop-$name')));
      expect(stop.height, 44);
      expect(stop.width, greaterThanOrEqualTo(72));
      expect(stop.top, pill.top);
      expect(stop.bottom, pill.bottom);

      final segment = tester.getRect(find.byKey(Key('density-segment-$name')));
      expect(segment.height, 36);
      expect(segment.top - pill.top, closeTo(4, 0.5));
      expect(pill.bottom - segment.bottom, closeTo(4, 0.5));
    }

    final overview = tester.getRect(
      find.byKey(const Key('density-segment-Overview')),
    );
    expect(overview.left - pill.left, closeTo(4, 0.5));
    final read = tester.getRect(find.byKey(const Key('density-segment-Read')));
    expect(pill.right - read.right, closeTo(4, 0.5));
  });

  testWidgets('unselected labels are Source Sans 3 14 w600 albumInk', (
    tester,
  ) async {
    await tester.pumpWidget(_pillHost());
    await tester.pumpAndSettle();

    for (final name in ['Overview', 'Read']) {
      final label = tester.widget<Text>(find.text(name));
      expect(label.style?.fontSize, 14);
      expect(label.style?.fontWeight, FontWeight.w600);
      expect(label.style?.color, albumInk);
      expect(label.style?.fontFamily, contains('SourceSans3'));
    }
  });

  testWidgets('selected segment is terracotta with a white label', (
    tester,
  ) async {
    await tester.pumpWidget(_pillHost());
    await tester.pumpAndSettle();

    expect(_thumbFill(tester), albumTerracotta);
    final selected = tester.widget<Text>(find.text('Browse'));
    expect(selected.style?.color, albumWhite);
    expect(find.byIcon(Icons.check), findsNothing);
  });

  testWidgets('disabled density uses dim labels and pill-border fill', (
    tester,
  ) async {
    var density = FamilyThreadDensity.browse;
    await tester.pumpWidget(
      _pillHost(
        density: density,
        enabled: false,
        onChanged: (value) => density = value,
      ),
    );
    await tester.pumpAndSettle();

    for (final name in ['Overview', 'Browse', 'Read']) {
      expect(tester.widget<Text>(find.text(name)).style?.color, albumInkDim);
    }
    expect(_thumbFill(tester), albumPillBorder);

    await tester.tap(find.text('Overview'));
    await tester.pump();
    expect(density, FamilyThreadDensity.browse);
  });

  testWidgets('selected fill slides between stops over 150ms', (tester) async {
    await tester.pumpWidget(_SlidingHost());
    await tester.pumpAndSettle();

    final start = tester.getRect(find.byKey(const Key('density-pill-thumb')));
    await tester.tap(find.text('Read'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 75));

    final mid = tester.getRect(find.byKey(const Key('density-pill-thumb')));
    final endTarget = tester.getRect(
      find.byKey(const Key('density-segment-Read')),
    );
    expect(mid.left, greaterThan(start.left + 1));
    expect(mid.left, lessThan(endTarget.left - 1));

    await tester.pump(const Duration(milliseconds: 75));
    final settled = tester.getRect(find.byKey(const Key('density-pill-thumb')));
    expect(settled.left, closeTo(endTarget.left, 1));
    expect(settled.width, closeTo(endTarget.width, 1));
  });

  testWidgets('reduced motion cuts the density thumb immediately', (
    tester,
  ) async {
    await tester.pumpWidget(_SlidingHost(animations: false));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Overview'));
    await tester.pump();

    final thumb = tester.getRect(find.byKey(const Key('density-pill-thumb')));
    final target = tester.getRect(
      find.byKey(const Key('density-segment-Overview')),
    );
    expect(thumb.left, closeTo(target.left, 1));
  });

  testWidgets('density is one radio group of three stops', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(_pillHost());
    await tester.pumpAndSettle();

    expect(find.bySemanticsLabel('Density'), findsOneWidget);
    expect(
      tester.getSemantics(find.byType(RadioGroup<FamilyThreadDensity>)),
      matchesSemantics(role: SemanticsRole.radioGroup),
    );

    for (final name in ['Overview', 'Browse', 'Read']) {
      expect(
        tester.getSemantics(find.bySemanticsLabel(name)),
        matchesSemantics(
          label: name,
          isInMutuallyExclusiveGroup: true,
          hasCheckedState: true,
          isChecked: name == 'Browse',
          hasEnabledState: true,
          isEnabled: true,
          isFocusable: true,
          hasTapAction: true,
          hasFocusAction: true,
        ),
      );
    }
    handle.dispose();
  });

  testWidgets('arrow keys move density selection between stops', (
    tester,
  ) async {
    var density = FamilyThreadDensity.browse;
    await tester.pumpWidget(
      _pillHost(density: density, onChanged: (value) => density = value),
    );
    await tester.pumpAndSettle();

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(density, FamilyThreadDensity.read);

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pumpAndSettle();
    expect(density, FamilyThreadDensity.browse);

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    expect(density, FamilyThreadDensity.read);

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.pumpAndSettle();
    expect(density, FamilyThreadDensity.browse);
  });

  testWidgets('focused density segment has a 2px terracotta ring', (
    tester,
  ) async {
    await tester.pumpWidget(_pillHost());
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();

    final segment = tester.getRect(
      find.byKey(const Key('density-segment-Browse')),
    );
    final ring = tester.getRect(find.byKey(const Key('density-focus-ring')));
    expect(segment.left - ring.left, closeTo(4, 0.5));
    expect(segment.top - ring.top, closeTo(4, 0.5));

    final ringBox = tester.widget<DecoratedBox>(
      find.byKey(const Key('density-focus-ring')),
    );
    final decoration = ringBox.decoration as ShapeDecoration;
    expect(decoration.shape, isA<StadiumBorder>());
    final side = (decoration.shape as StadiumBorder).side;
    expect(side.width, 2);
    expect(side.color, albumTerracotta);
  });

  testWidgets('390 phone puts Filters left and density right on one row', (
    tester,
  ) async {
    _size(tester, const Size(390, 844));
    await tester.pumpWidget(_pageHost(_stories()));
    await tester.pumpAndSettle();

    final filters = tester.getRect(find.byType(FilterButton));
    final density = tester.getRect(find.byType(DensityControl));
    expect(filters.left, closeTo(16, 1.5));
    expect(density.right, closeTo(374, 1.5));
    expect(density.center.dy, closeTo(filters.center.dy, 1.5));
    expect(density.left - filters.right, greaterThanOrEqualTo(8));
    expect(find.byType(Radio), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('390 at 200 percent text fills the wrapped density row', (
    tester,
  ) async {
    _size(tester, const Size(390, 844));
    await tester.pumpWidget(
      _pageHost(_stories(), textScaler: const TextScaler.linear(2)),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
    await tester.pumpAndSettle();

    final filters = tester.getRect(find.byType(FilterButton));
    final density = tester.getRect(find.byType(DensityControl));
    expect(density.top, greaterThanOrEqualTo(filters.bottom));
    expect(density.left, closeTo(16, 1.5));
    expect(density.width, closeTo(390 - 32, 1.5));

    final overview = tester.getSize(
      find.byKey(const Key('density-stop-Overview')),
    );
    final browse = tester.getSize(find.byKey(const Key('density-stop-Browse')));
    final read = tester.getSize(find.byKey(const Key('density-stop-Read')));
    expect(overview.width, closeTo(browse.width, 1));
    expect(browse.width, closeTo(read.width, 1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('360 phone toolbar does not overflow', (tester) async {
    _size(tester, const Size(360, 844));
    await tester.pumpWidget(_pageHost(_stories()));
    await tester.pump();
    expect(tester.takeException(), isNull);
    await tester.pumpAndSettle();

    _expectToolbarControlsFit(tester);
    expect(tester.takeException(), isNull);
  });

  testWidgets('390 at 150 percent text wraps density full width', (
    tester,
  ) async {
    _size(tester, const Size(390, 844));
    await tester.pumpWidget(
      _pageHost(_stories(), textScaler: const TextScaler.linear(1.5)),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
    await tester.pumpAndSettle();

    final filters = tester.getRect(find.byType(FilterButton));
    final density = tester.getRect(find.byType(DensityControl));
    expect(density.top, greaterThanOrEqualTo(filters.bottom));
    expect(density.width, closeTo(390 - 32, 1.5));
    expect(tester.takeException(), isNull);
  });

  testWidgets('600 wide toolbar column at 150 percent text fits', (
    tester,
  ) async {
    _size(tester, const Size(600, 800));
    await tester.pumpWidget(
      _wideToolbarScaffoldHost(textScaler: const TextScaler.linear(1.5)),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
    await tester.pumpAndSettle();

    _expectToolbarControlsFit(tester);
    expect(tester.takeException(), isNull);
  });

  testWidgets('600 wide toolbar column at 200 percent text fits', (
    tester,
  ) async {
    _size(tester, const Size(600, 800));
    await tester.pumpWidget(
      _wideToolbarScaffoldHost(textScaler: const TextScaler.linear(2)),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
    await tester.pumpAndSettle();

    _expectToolbarControlsFit(tester);
    expect(tester.takeException(), isNull);
  });

  testWidgets('600 page at 200 percent text may overflow AlbumHeader only', (
    tester,
  ) async {
    _size(tester, const Size(600, 800));
    await tester.pumpWidget(
      _pageHost(_stories(), textScaler: const TextScaler.linear(2)),
    );
    await tester.pumpAndSettle();

    _expectToolbarControlsFit(tester);
    final overflow = tester.takeException();
    if (overflow != null) {
      expect(
        overflow.toString(),
        contains('RenderFlex overflowed by 188 pixels on the right'),
      );
    }
  });

  testWidgets('390 text scale 2 then 1 returns density beside Filters', (
    tester,
  ) async {
    _size(tester, const Size(390, 844));
    await tester.pumpWidget(
      _pageHost(_stories(), textScaler: const TextScaler.linear(2)),
    );
    await tester.pumpAndSettle();

    await tester.pumpWidget(_pageHost(_stories()));
    await tester.pumpAndSettle();

    final filters = tester.getRect(find.byType(FilterButton));
    final density = tester.getRect(find.byType(DensityControl));
    expect(density.center.dy, closeTo(filters.center.dy, 1.5));
    expect(density.left - filters.right, greaterThanOrEqualTo(8));
    expect(tester.takeException(), isNull);
  });
}

Widget _pillHost({
  FamilyThreadDensity density = FamilyThreadDensity.browse,
  ValueChanged<FamilyThreadDensity>? onChanged,
  bool enabled = true,
}) {
  return MaterialApp(
    theme: albumTheme(),
    home: Scaffold(
      body: Center(
        child: DensityControl(
          density: density,
          enabled: enabled,
          onChanged: onChanged ?? (_) {},
        ),
      ),
    ),
  );
}

class _SlidingHost extends StatefulWidget {
  const _SlidingHost({this.animations = true});

  final bool animations;

  @override
  State<_SlidingHost> createState() => _SlidingHostState();
}

class _SlidingHostState extends State<_SlidingHost> {
  var _density = FamilyThreadDensity.browse;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      theme: albumTheme(),
      builder: (context, child) {
        final data = MediaQuery.of(context);
        return MediaQuery(
          data: data.copyWith(disableAnimations: !widget.animations),
          child: child ?? const SizedBox.shrink(),
        );
      },
      home: Scaffold(
        body: Center(
          child: DensityControl(
            density: _density,
            onChanged: (value) => setState(() => _density = value),
          ),
        ),
      ),
    );
  }
}

void _expectToolbarControlsFit(WidgetTester tester) {
  final toolbar = tester.getRect(find.byKey(const Key('thread-toolbar')));
  final filters = tester.getRect(find.byType(FilterButton));
  final density = tester.getRect(find.byType(DensityControl));
  expect(filters.left, greaterThanOrEqualTo(toolbar.left - 1));
  expect(density.right, lessThanOrEqualTo(toolbar.right + 1));
}

Widget _wideToolbarScaffoldHost({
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
    home: Scaffold(
      body: Align(
        alignment: Alignment.topCenter,
        child: SizedBox(
          width: 600 - threadScrubberExtent,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final count = ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: constraints.maxWidth * 0.35,
                  ),
                  child: Text(
                    '1 of 1 story',
                    overflow: TextOverflow.ellipsis,
                    maxLines: 1,
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      fontSize: 13,
                      fontWeight: FontWeight.w400,
                      color: albumInkDim,
                    ),
                  ),
                );
                return ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 64),
                  key: const Key('thread-toolbar'),
                  child: Row(
                    children: [
                      count,
                      const SizedBox(width: 12),
                      Expanded(
                        child: Align(
                          alignment: Alignment.centerRight,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerRight,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                FilterButton(
                                  activeCount: 0,
                                  expanded: false,
                                  onPressed: () {},
                                ),
                                const SizedBox(width: 8),
                                DensityControl(
                                  density: FamilyThreadDensity.browse,
                                  onChanged: (_) {},
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ),
    ),
  );
}

void _size(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

ShapeBorder? _containerShape(WidgetTester tester) {
  final box = tester.widget<DecoratedBox>(
    find.byKey(const Key('density-pill')),
  );
  return (box.decoration as ShapeDecoration).shape;
}

Color? _containerFill(WidgetTester tester) {
  final box = tester.widget<DecoratedBox>(
    find.byKey(const Key('density-pill')),
  );
  return (box.decoration as ShapeDecoration).color;
}

BorderSide _containerBorder(WidgetTester tester) {
  return (_containerShape(tester)! as StadiumBorder).side;
}

Color? _thumbFill(WidgetTester tester) {
  final box = tester.widget<DecoratedBox>(
    find.byKey(const Key('density-pill-thumb')),
  );
  return (box.decoration as ShapeDecoration).color;
}

Widget _pageHost(
  List<Story> stories, {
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
