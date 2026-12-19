import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tell_me_a_story/core/theme/album_theme.dart';
import 'package:tell_me_a_story/features/family_thread/chip_connector.dart';

void main() {
  testWidgets('unfocused connector is 1px tall and albumPillBorder', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(const ChipConnector(width: 40, focused: false)),
    );

    expect(tester.getSize(find.byType(ChipConnector)), const Size(40, 1));
    expect(_color(tester), albumPillBorder);
    expect(
      find.descendant(
        of: find.byType(ChipConnector),
        matching: find.byType(ExcludeSemantics),
      ),
      findsOneWidget,
    );
  });

  testWidgets('focused connector is 1px tall and albumTerracotta', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(const ChipConnector(width: 40, focused: true)),
    );

    expect(tester.getSize(find.byType(ChipConnector)), const Size(40, 1));
    expect(_color(tester), albumTerracotta);
  });

  testWidgets('connector colour swap is 150ms and cuts when animations off', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(const ChipConnector(width: 40, focused: false)),
    );
    expect(_duration(tester), const Duration(milliseconds: 150));

    await tester.pumpWidget(
      _host(
        const ChipConnector(width: 40, focused: false),
        disableAnimations: true,
      ),
    );
    expect(_duration(tester), Duration.zero);
  });
}

Color? _color(WidgetTester tester) {
  final box = tester.widget<AnimatedContainer>(
    find.descendant(
      of: find.byType(ChipConnector),
      matching: find.byType(AnimatedContainer),
    ),
  );
  return (box.decoration as BoxDecoration?)?.color;
}

Duration _duration(WidgetTester tester) {
  return tester
      .widget<AnimatedContainer>(
        find.descendant(
          of: find.byType(ChipConnector),
          matching: find.byType(AnimatedContainer),
        ),
      )
      .duration;
}

Widget _host(Widget child, {bool disableAnimations = false}) {
  return MaterialApp(
    theme: albumTheme(),
    home: MediaQuery(
      data: MediaQueryData(disableAnimations: disableAnimations),
      child: Scaffold(body: Center(child: child)),
    ),
  );
}
