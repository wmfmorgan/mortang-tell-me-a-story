import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

void expectOpenStoryTarget(WidgetTester tester) {
  final size = tester.getSize(find.byKey(const Key('open-story')));
  expect(size.height, greaterThanOrEqualTo(48));
  expect(size.width, greaterThanOrEqualTo(48));
}

/// The Open story button's own render box accepts a hit on its center.
void expectOpenStoryButtonSelfHitTarget(WidgetTester tester) {
  final finder = find.byKey(const Key('open-story'));
  final target = tester.renderObject<RenderBox>(finder);
  final result = BoxHitTestResult();
  expect(
    target.hitTest(result, position: target.size.center(Offset.zero)),
    isTrue,
  );
}
