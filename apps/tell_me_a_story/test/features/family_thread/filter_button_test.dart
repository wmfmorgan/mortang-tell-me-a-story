import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:tell_me_a_story/core/theme/album_theme.dart';
import 'package:tell_me_a_story/features/family_thread/filter_button.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  testWidgets('inactive Filters pill is a 44 stadium with tune icon', (
    tester,
  ) async {
    await tester.pumpWidget(_host(const FilterButton(activeCount: 0)));

    final pill = tester.getRect(find.byKey(const Key('filters-pill')));
    expect(pill.height, 44);
    expect(_shape(tester), isA<StadiumBorder>());
    expect(_fill(tester), albumPillFill);
    expect(_border(tester).color, albumPillBorder);
    expect(_border(tester).width, 1);

    final icon = tester.widget<Icon>(find.byIcon(Icons.tune));
    expect(icon.size, 20);
    expect(icon.color, albumInk);
    final iconRect = tester.getRect(find.byIcon(Icons.tune));
    final labelRect = tester.getRect(find.text('Filters'));
    expect(iconRect.left - pill.left, closeTo(16, 1));
    expect(labelRect.left - iconRect.right, closeTo(8, 1));
    expect(pill.right - labelRect.right, closeTo(16, 1));

    final label = tester.widget<Text>(find.text('Filters'));
    expect(label.style?.fontSize, 14);
    expect(label.style?.fontWeight, FontWeight.w600);
    expect(label.style?.color, albumInk);
    expect(label.style?.fontFamily, contains('SourceSans3'));
  });

  testWidgets('active Filters pill uses sageTint fill and Filters · k', (
    tester,
  ) async {
    await tester.pumpWidget(_host(const FilterButton(activeCount: 2)));

    expect(find.text('Filters · 2'), findsOneWidget);
    expect(_fill(tester), sageTint);
    expect(_border(tester).color, albumSage);
    expect(_border(tester).width, 1);
    expect(tester.widget<Icon>(find.byIcon(Icons.tune)).color, albumInk);
    expect(
      tester.widget<Text>(find.text('Filters · 2')).style?.color,
      albumInk,
    );
  });

  testWidgets('inactive hover and press use albumPaleRose', (tester) async {
    await tester.pumpWidget(
      _host(FilterButton(activeCount: 0, onPressed: () {})),
    );
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    await mouse.moveTo(tester.getCenter(find.byKey(const Key('filters-pill'))));
    await tester.pump();
    expect(_fill(tester), albumPaleRose);

    final press = await tester.startGesture(
      tester.getCenter(find.byKey(const Key('filters-pill'))),
    );
    await tester.pump();
    expect(_fill(tester), albumPaleRose);
    await press.up();
  });

  testWidgets('active hover and press stay sageTint', (tester) async {
    await tester.pumpWidget(
      _host(FilterButton(activeCount: 1, onPressed: () {})),
    );
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    await mouse.moveTo(tester.getCenter(find.byKey(const Key('filters-pill'))));
    await tester.pump();
    expect(_fill(tester), sageTint);

    final press = await tester.startGesture(
      tester.getCenter(find.byKey(const Key('filters-pill'))),
    );
    await tester.pump();
    expect(_fill(tester), sageTint);
    await press.up();
  });

  testWidgets('keyboard focus draws a 2px terracotta stadium ring', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(FilterButton(activeCount: 0, onPressed: () {})),
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();

    final pill = tester.getRect(find.byKey(const Key('filters-pill')));
    final ring = tester.getRect(find.byKey(const Key('filters-pill-ring')));
    expect(pill.left - ring.left, closeTo(4, 0.5));
    expect(pill.top - ring.top, closeTo(4, 0.5));
    expect(ring.height, closeTo(52, 0.5));

    final ringBox = tester.widget<Container>(
      find.byKey(const Key('filters-pill-ring')),
    );
    final decoration = ringBox.decoration! as ShapeDecoration;
    expect(decoration.shape, isA<StadiumBorder>());
    final side = (decoration.shape as StadiumBorder).side;
    expect(side.width, 2);
    expect(side.color, albumTerracotta);
  });

  testWidgets('Filters pill is a button named by its visible text', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _host(FilterButton(activeCount: 0, onPressed: () {}, expanded: false)),
    );
    expect(
      tester.getSemantics(find.byType(FilterButton)),
      isSemantics(
        isButton: true,
        isEnabled: true,
        hasTapAction: true,
        isExpanded: false,
        label: 'Filters',
      ),
    );

    await tester.pumpWidget(
      _host(FilterButton(activeCount: 2, onPressed: () {}, expanded: true)),
    );
    expect(
      tester.getSemantics(find.byType(FilterButton)),
      isSemantics(
        isButton: true,
        isEnabled: true,
        hasTapAction: true,
        isExpanded: true,
        label: 'Filters · 2',
      ),
    );
    handle.dispose();
  });

  testWidgets('Filters pill uses no splash factory wash', (tester) async {
    await tester.pumpWidget(_host(const FilterButton(activeCount: 0)));
    final ink = tester.widget<InkWell>(
      find.descendant(
        of: find.byType(FilterButton),
        matching: find.byType(InkWell),
      ),
    );
    expect(ink.splashFactory, NoSplash.splashFactory);
  });
}

Widget _host(FilterButton button) {
  return MaterialApp(
    theme: albumTheme(),
    home: Scaffold(body: Center(child: button)),
  );
}

Material _pill(WidgetTester tester) {
  return tester.widget<Material>(find.byKey(const Key('filters-pill')));
}

Color? _fill(WidgetTester tester) => _pill(tester).color;

ShapeBorder? _shape(WidgetTester tester) => _pill(tester).shape;

BorderSide _border(WidgetTester tester) {
  return (_shape(tester)! as StadiumBorder).side;
}
