import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tell_me_a_story/core/theme/album_theme.dart';
import 'package:tell_me_a_story/features/family_thread/beat_node.dart';

void main() {
  testWidgets('unfocused overview node is a 12 hollow pill circle', (
    tester,
  ) async {
    await tester.pumpWidget(_host(const BeatNode(focused: false)));

    expect(tester.getSize(find.byType(BeatNode)), const Size(12, 12));
    final box = _decoration(tester);
    expect(box.color, albumPillFill);
    expect(box.shape, BoxShape.circle);
    expect(box.border?.top.color, albumInkFaint);
    expect(box.border?.top.width, 1.5);
    expect(
      find.descendant(
        of: find.byType(BeatNode),
        matching: find.byType(ExcludeSemantics),
      ),
      findsOneWidget,
    );
  });

  testWidgets('focused overview node is a 12 filled terracotta circle', (
    tester,
  ) async {
    await tester.pumpWidget(_host(const BeatNode(focused: true)));

    expect(tester.getSize(find.byType(BeatNode)), const Size(12, 12));
    final box = _decoration(tester);
    expect(box.color, albumTerracotta);
    expect(box.border, isNull);
  });
}

BoxDecoration _decoration(WidgetTester tester) {
  final box = tester.widget<DecoratedBox>(
    find.descendant(
      of: find.byType(BeatNode),
      matching: find.byType(DecoratedBox),
    ),
  );
  return box.decoration as BoxDecoration;
}

Widget _host(Widget child) {
  return MaterialApp(
    theme: albumTheme(),
    home: Scaffold(body: Center(child: child)),
  );
}
