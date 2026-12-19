import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:tell_me_a_story/core/theme/album_theme.dart';
import 'package:tell_me_a_story/features/family_thread/year_chip.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  testWidgets('unfocused year chip is 24 tall with parchment fill', (
    tester,
  ) async {
    await tester.pumpWidget(_host(const YearChip(year: 1996, focused: false)));

    final chip = tester.getRect(find.byType(YearChip));
    expect(chip.height, 24);
    final label = tester.widget<Text>(find.text('1996'));
    expect(label.maxLines, 1);
    expect(label.softWrap, isFalse);
    expect(label.style?.fontSize, 12);
    expect(label.style?.fontWeight, FontWeight.w600);
    expect(label.style?.color, albumInkDim);
    expect(label.style?.fontFamily, contains('SourceSans3'));
    final text = tester.getRect(find.text('1996'));
    expect(text.left - chip.left, closeTo(8, 1.5));
    expect(chip.right - text.right, closeTo(8, 1.5));
    final box = _decoration(tester);
    expect(box.color, albumParchment);
    expect(box.border?.top.color, albumPillBorder);
    expect(box.border?.top.width, 1);
  });

  testWidgets('focused year chip is 28 tall with terracotta fill', (
    tester,
  ) async {
    await tester.pumpWidget(_host(const YearChip(year: 1996, focused: true)));

    final chip = tester.getRect(find.byType(YearChip));
    expect(chip.height, 28);
    final label = tester.widget<Text>(find.text('1996'));
    expect(label.style?.fontSize, 13);
    expect(label.style?.fontWeight, FontWeight.w700);
    expect(label.style?.color, albumWhite);
    final text = tester.getRect(find.text('1996'));
    expect(text.left - chip.left, closeTo(10, 1));
    expect(chip.right - text.right, closeTo(10, 1));
    final box = _decoration(tester);
    expect(box.color, albumTerracotta);
    expect(box.border, isNull);
  });

  testWidgets('year chip is excluded from semantics and taps call onTap', (
    tester,
  ) async {
    var taps = 0;
    await tester.pumpWidget(
      _host(YearChip(year: 1996, focused: false, onTap: () => taps++)),
    );

    expect(
      find.descendant(
        of: find.byType(YearChip),
        matching: find.byType(ExcludeSemantics),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(of: find.byType(YearChip), matching: find.byType(Focus)),
      findsNothing,
    );
    expect(
      find.descendant(
        of: find.byType(YearChip),
        matching: find.byType(InkWell),
      ),
      findsNothing,
    );
    await tester.tap(find.byType(YearChip));
    expect(taps, 1);
  });

  testWidgets('year chip colour swap is 150ms and cuts when animations off', (
    tester,
  ) async {
    await tester.pumpWidget(_host(const YearChip(year: 1996, focused: false)));
    expect(_duration(tester), const Duration(milliseconds: 150));

    await tester.pumpWidget(
      _host(
        const YearChip(year: 1996, focused: false),
        disableAnimations: true,
      ),
    );
    expect(_duration(tester), Duration.zero);
  });

  testWidgets('year chip at 200 percent stays one line and grows', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        const YearChip(year: 1996, focused: false),
        textScaler: const TextScaler.linear(2),
      ),
    );

    final label = tester.widget<Text>(find.text('1996'));
    expect(label.maxLines, 1);
    expect(label.softWrap, isFalse);
    expect(label.overflow, isNot(TextOverflow.ellipsis));
    expect(tester.getSize(find.byType(YearChip)).height, greaterThan(24));
    expect(find.text('1996'), findsOneWidget);
  });
}

BoxDecoration _decoration(WidgetTester tester) {
  final box = tester.widget<DecoratedBox>(
    find.descendant(
      of: find.byType(YearChip),
      matching: find.byType(DecoratedBox),
    ),
  );
  return box.decoration as BoxDecoration;
}

Duration _duration(WidgetTester tester) {
  return tester
      .widget<AnimatedContainer>(
        find.descendant(
          of: find.byType(YearChip),
          matching: find.byType(AnimatedContainer),
        ),
      )
      .duration;
}

Widget _host(
  Widget child, {
  bool disableAnimations = false,
  TextScaler textScaler = TextScaler.noScaling,
}) {
  return MaterialApp(
    theme: albumTheme(),
    home: MediaQuery(
      data: MediaQueryData(
        disableAnimations: disableAnimations,
        textScaler: textScaler,
      ),
      child: Scaffold(body: Center(child: child)),
    ),
  );
}
