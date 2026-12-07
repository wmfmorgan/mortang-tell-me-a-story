import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:tell_me_a_story/core/theme/album_theme.dart';
import 'package:tell_me_a_story/features/family_thread/card_chips.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  testWidgets(
    'chips list people then place in at most 2 rows with the rest as +n',
    (tester) async {
      await tester.pumpWidget(
        _host(
          const CardChips(people: ['Ada', 'Bea'], place: 'Farm', maxWidth: 600),
          width: 600,
        ),
      );

      final ada = tester.getTopLeft(find.text('Ada'));
      final bea = tester.getTopLeft(find.text('Bea'));
      final farm = tester.getTopLeft(find.text('Farm'));
      expect(ada.dx, lessThan(bea.dx));
      expect(bea.dx, lessThan(farm.dx));
      expect(ada.dy, closeTo(farm.dy, 1));
      expect(find.byIcon(Icons.person), findsNWidgets(2));
      expect(find.byIcon(Icons.location_on), findsOneWidget);
      final faces = find.descendant(
        of: find.byType(CardChips),
        matching: find.byType(DecoratedBox),
      );
      expect(tester.getSize(faces.first).height, 28);
      final box = tester.widget<DecoratedBox>(faces.first);
      final decoration = box.decoration as BoxDecoration;
      expect(decoration.color, albumPillFill);
      expect(decoration.border?.top.color, albumPillBorder);
      expect(decoration.borderRadius, BorderRadius.circular(8));

      await tester.pumpWidget(
        _host(
          const CardChips(
            people: [
              'Annabelle',
              'Beatrice',
              'Catherine',
              'Dorothy',
              'Eleanor',
            ],
            place: 'Farmhouse',
            maxWidth: 140,
          ),
          width: 140,
        ),
      );

      expect(find.textContaining(RegExp(r'^\+\d+$')), findsOneWidget);
      final names = [
        'Annabelle',
        'Beatrice',
        'Catherine',
        'Dorothy',
        'Eleanor',
        'Farmhouse',
      ];
      final visible = names.where(
        (name) => find.text(name).evaluate().isNotEmpty,
      );
      expect(visible.length, inInclusiveRange(1, 5));
      expect(find.text('Annabelle'), findsOneWidget);
      expect(find.byIcon(Icons.location_on), findsNothing);
      final chips = find.descendant(
        of: find.byType(CardChips),
        matching: find.byType(DecoratedBox),
      );
      var minTop = double.infinity;
      var maxBottom = 0.0;
      for (var i = 0; i < chips.evaluate().length; i++) {
        final rect = tester.getRect(chips.at(i));
        if (rect.top < minTop) minTop = rect.top;
        if (rect.bottom > maxBottom) maxBottom = rect.bottom;
      }
      expect(chips, findsWidgets);
      expect(maxBottom - minTop, lessThanOrEqualTo(28 + 8 + 28 + 0.5));
    },
  );

  testWidgets('chips have no semantics and no focus', (tester) async {
    final before = FocusNode();
    final after = FocusNode();
    addTearDown(before.dispose);
    addTearDown(after.dispose);
    await tester.pumpWidget(
      MaterialApp(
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
      ),
    );

    expect(find.bySemanticsLabel('Ada'), findsNothing);
    expect(find.bySemanticsLabel('Farm'), findsNothing);
    expect(
      find.descendant(
        of: find.byType(CardChips),
        matching: find.byType(GestureDetector),
      ),
      findsNothing,
    );

    before.requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(after.hasPrimaryFocus, isTrue);
  });
}

Widget _host(Widget child, {required double width}) {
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
