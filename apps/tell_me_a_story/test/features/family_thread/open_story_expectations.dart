import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void expectOpenStoryTarget(WidgetTester tester) {
  final key = const Key('open-story');
  final label = tester.getSize(find.byKey(key));
  expect(label.height, greaterThanOrEqualTo(44));
  expect(label.width, greaterThanOrEqualTo(44));
  final center = tester.getCenter(find.byKey(key));
  const half = 24.0;
  expect(tester.hitTestOnBinding(center), isNotNull);
  expect(tester.hitTestOnBinding(center.translate(0, -half)), isNotNull);
  expect(tester.hitTestOnBinding(center.translate(0, half)), isNotNull);
}
