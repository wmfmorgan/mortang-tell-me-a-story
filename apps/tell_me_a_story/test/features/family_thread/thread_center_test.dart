import 'package:flutter_test/flutter_test.dart';
import 'package:tell_me_a_story/features/family_thread/thread_center.dart';

void main() {
  test('nearest on-screen row skips ineligible rows', () {
    final built = [
      (index: 0, centerY: 10.0),
      (index: 1, centerY: 40.0),
      (index: 2, centerY: 70.0),
    ];
    expect(
      nearestOnScreen(
        built: built,
        focusLineY: 42,
        eligible: (index) => index != 1,
      ),
      2,
    );
  });

  test('an exact tie prefers the later row', () {
    expect(
      nearestOnScreen(
        built: [(index: 0, centerY: 10), (index: 2, centerY: 10)],
        focusLineY: 10,
        eligible: (_) => true,
      ),
      2,
    );
  });

  test('a later row 1 px farther loses to the nearer row', () {
    expect(
      nearestOnScreen(
        built: [(index: 0, centerY: 10), (index: 2, centerY: 11)],
        focusLineY: 10,
        eligible: (_) => true,
      ),
      0,
    );
  });

  test('held row wins only while the focus line is inside it', () {
    final built = [(index: 0, centerY: 50.0), (index: 1, centerY: 110.0)];
    const held = (index: 0, top: 0.0, bottom: 100.0);
    expect(
      nearestOnScreen(
        built: built,
        focusLineY: 90,
        eligible: (_) => true,
        held: held,
      ),
      0,
    );
    expect(
      nearestOnScreen(
        built: built,
        focusLineY: 104,
        eligible: (_) => true,
        held: held,
      ),
      1,
    );
  });

  test('nearest on-screen row is -1 when nothing is eligible', () {
    expect(
      nearestOnScreen(
        built: [(index: 0, centerY: 10.0)],
        focusLineY: 10,
        eligible: (_) => false,
      ),
      -1,
    );
  });
}
