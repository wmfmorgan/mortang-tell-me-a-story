import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void expectOpenStoryTarget(WidgetTester tester) {
  final size = tester.getSize(find.byKey(const Key('open-story')));
  expect(size.height, greaterThanOrEqualTo(48));
  expect(size.width, greaterThanOrEqualTo(48));
}
