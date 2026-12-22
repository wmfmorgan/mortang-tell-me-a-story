import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:tell_me_a_story/core/theme/album_theme.dart';
import 'package:tell_me_a_story/features/family_thread/card_chips.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  testWidgets('chips list people then place on one row', (tester) async {
    await _pump(
      tester,
      const CardChips(people: ['Ada', 'Bea'], place: 'Farm', maxWidth: 600),
      600,
    );
    _expectPeopleThenPlace(tester);
    _expectChipFace(tester);
  });

  testWidgets(
    'chips list people then place in at most 2 rows with the rest as +n',
    (tester) async {
      const names = [
        'Annabelle',
        'Beatrice',
        'Catherine',
        'Dorothy',
        'Eleanor',
        'Farmhouse',
      ];
      await _pump(
        tester,
        const CardChips(
          people: ['Annabelle', 'Beatrice', 'Catherine', 'Dorothy', 'Eleanor'],
          place: 'Farmhouse',
          maxWidth: 140,
        ),
        140,
      );
      final plus = find.textContaining(RegExp(r'^\+\d+$'));
      expect(plus, findsOneWidget);
      final n = int.parse(tester.widget<Text>(plus).data!.substring(1));
      final visible = names
          .where((name) => find.text(name).evaluate().isNotEmpty)
          .length;
      expect(visible + n, names.length);
      expect(find.text('Annabelle'), findsOneWidget);
      expect(find.byIcon(Icons.location_on), findsNothing);
      expect(_span(tester), lessThanOrEqualTo(28 + 8 + 28 + 0.5));
    },
  );

  testWidgets('chips have no semantics and no focus', (tester) async {
    final before = FocusNode();
    final after = FocusNode();
    addTearDown(before.dispose);
    addTearDown(after.dispose);
    await tester.pumpWidget(_focusHost(before, after));

    expect(find.text('Ada'), findsOneWidget);
    expect(find.text('Farm'), findsOneWidget);
    expect(find.bySemanticsLabel('Ada'), findsNothing);
    expect(find.bySemanticsLabel('Farm'), findsNothing);
    expect(_inside(find.byType(GestureDetector)), findsNothing);
    expect(_inside(find.byType(InkWell)), findsNothing);

    before.requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(after.hasPrimaryFocus, isTrue);
  });

  testWidgets('chips keep a single row when maxRows is 1', (tester) async {
    const people = ['Ada', 'Bea', 'Cam', 'Dee', 'Eli'];
    final width = await _widthForTwoChips(tester);
    await _pump(tester, CardChips(people: people, maxWidth: width), width);
    final twoRows = _span(tester);
    expect(twoRows, greaterThan(28.5));
    expect(find.textContaining(RegExp(r'^\+\d+$')), findsOneWidget);

    await _pump(
      tester,
      CardChips(people: people, maxWidth: width, maxRows: 1),
      width,
    );
    final plus = find.textContaining(RegExp(r'^\+\d+$'));
    expect(_span(tester), lessThanOrEqualTo(28.5));
    expect(_span(tester), lessThan(twoRows));
    expect(find.text('Ada'), findsOneWidget);
    expect(plus, findsOneWidget);
    expect(find.text('Eli'), findsNothing);
    expect(
      tester.getTopLeft(find.text('Ada')).dx,
      lessThan(tester.getTopLeft(plus).dx),
    );
  });

  testWidgets('a chip wider than the row stays inside it', (tester) async {
    const name = 'Annabelle-with-a-very-long-family-name';
    await _pump(tester, const CardChips(people: [name], maxWidth: 80), 80);
    expect(find.text(name), findsOneWidget);
    final box = tester.getSize(_inside(find.byType(DecoratedBox)).first);
    expect(box.width, lessThanOrEqualTo(80));
    expect(box.height, 28);
    expect(tester.takeException(), isNull);
  });
}

void _expectPeopleThenPlace(WidgetTester tester) {
  final ada = tester.getTopLeft(find.text('Ada'));
  final bea = tester.getTopLeft(find.text('Bea'));
  final farm = tester.getTopLeft(find.text('Farm'));
  expect(ada.dx, lessThan(bea.dx));
  expect(bea.dx, lessThan(farm.dx));
  expect(ada.dy, closeTo(farm.dy, 1));
  expect(find.byIcon(Icons.person), findsNWidgets(2));
  expect(find.byIcon(Icons.location_on), findsOneWidget);
}

void _expectChipFace(WidgetTester tester) {
  final faces = _inside(find.byType(DecoratedBox));
  expect(tester.getSize(faces.first).height, 28);
  final decoration =
      tester.widget<DecoratedBox>(faces.first).decoration as BoxDecoration;
  expect(decoration.color, albumPillFill);
  expect(decoration.border?.top.color, albumPillBorder);
  expect(decoration.border?.top.width, 1);
  expect(decoration.borderRadius, BorderRadius.circular(8));
  final padding = tester.widget<Padding>(
    find.descendant(of: faces.first, matching: find.byType(Padding)),
  );
  expect(padding.padding, const EdgeInsets.symmetric(horizontal: 8));
  final text = tester.widget<Text>(find.text('Ada'));
  expect(text.style?.fontSize, 13);
  expect(text.style?.color, albumInk);
  expect(text.style?.fontFamily, contains('SourceSans3'));
  final icon = tester.widget<Icon>(find.byIcon(Icons.person).first);
  expect(icon.size, 16);
  expect(icon.color, albumInk);
}

Future<double> _widthForTwoChips(WidgetTester tester) async {
  await _pump(tester, const CardChips(people: ['Ada'], maxWidth: 800), 800);
  final chip = tester.getSize(_inside(find.byType(DecoratedBox)).first).width;
  // Each chip's text measure is 2px short of the paint, so a pair needs 4px.
  return chip * 2 + 8 + 4;
}

double _span(WidgetTester tester) {
  final chips = _inside(find.byType(DecoratedBox));
  var top = double.infinity;
  var bottom = 0.0;
  for (var i = 0; i < chips.evaluate().length; i++) {
    final rect = tester.getRect(chips.at(i));
    if (rect.top < top) top = rect.top;
    if (rect.bottom > bottom) bottom = rect.bottom;
  }
  return bottom - top;
}

Finder _inside(Finder matching) {
  return find.descendant(of: find.byType(CardChips), matching: matching);
}

Future<void> _pump(WidgetTester tester, CardChips chips, double width) {
  return tester.pumpWidget(_host(chips, width));
}

Widget _host(Widget child, double width) {
  return MaterialApp(
    theme: albumTheme(),
    home: Scaffold(
      body: Align(
        alignment: Alignment.topLeft,
        child: SizedBox(width: width, child: child),
      ),
    ),
  );
}

Widget _focusHost(FocusNode before, FocusNode after) {
  return MaterialApp(
    theme: albumTheme(),
    home: Scaffold(
      body: Column(
        children: [
          TextButton(
            focusNode: before,
            onPressed: () {},
            child: const Text('Before'),
          ),
          const CardChips(people: ['Ada'], place: 'Farm', maxWidth: 400),
          TextButton(
            focusNode: after,
            onPressed: () {},
            child: const Text('After'),
          ),
        ],
      ),
    ),
  );
}
