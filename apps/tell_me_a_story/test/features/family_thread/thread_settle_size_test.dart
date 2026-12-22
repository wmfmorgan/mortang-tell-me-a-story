import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tell_me_a_story/features/family_thread/thread_settle_size.dart';

void main() {
  testWidgets('a null from keeps the child natural height', (tester) async {
    final animation = AnimationController(
      vsync: tester,
      duration: const Duration(milliseconds: 200),
    );
    addTearDown(animation.dispose);
    await _pump(tester, animation: animation, from: null, height: 80);

    expect(_height(tester), 80);
    final measured = ThreadSettleSize.measurementOf(
      tester.element(find.byType(ThreadSettleSize)),
    );
    expect(measured?.from, isNull);
    expect(measured?.full, 80);
    animation.value = 0.4;
    await tester.pump();
    expect(_height(tester), 80);
  });

  testWidgets('height lerps from the start height to the natural height', (
    tester,
  ) async {
    final animation = AnimationController(
      vsync: tester,
      duration: const Duration(milliseconds: 200),
      value: 0,
    );
    addTearDown(animation.dispose);
    await _pump(tester, animation: animation, from: 40, height: 100);

    expect(_height(tester), closeTo(40, 0.5));
    animation.value = 0.5;
    await tester.pump();
    expect(_height(tester), closeTo(70, 0.5));
    animation.value = 1;
    await tester.pump();
    expect(_height(tester), closeTo(100, 0.5));
  });

  testWidgets('a stopped animation holds the in-between height', (
    tester,
  ) async {
    final animation = AnimationController(
      vsync: tester,
      duration: const Duration(milliseconds: 200),
    );
    addTearDown(animation.dispose);
    await _pump(tester, animation: animation, from: 40, height: 100);

    animation.animateTo(1, curve: Curves.linear);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    final mid = _height(tester);
    expect(mid, greaterThan(50));
    expect(mid, lessThan(90));

    animation.stop();
    await tester.pump(const Duration(milliseconds: 500));
    expect(_height(tester), closeTo(mid, 0.5));
  });
}

Future<void> _pump(
  WidgetTester tester, {
  required Animation<double> animation,
  required double? from,
  required double height,
}) {
  return tester.pumpWidget(
    Directionality(
      textDirection: TextDirection.ltr,
      child: Align(
        alignment: Alignment.topLeft,
        child: ThreadSettleSize(
          animation: animation,
          from: from,
          child: SizedBox(width: 120, height: height),
        ),
      ),
    ),
  );
}

double _height(WidgetTester tester) {
  return tester.getSize(find.byType(ThreadSettleSize)).height;
}
