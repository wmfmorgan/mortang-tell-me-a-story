import 'package:flutter_test/flutter_test.dart';
import 'package:tell_me_a_story/features/family_thread/thread_row_metrics.dart';

void main() {
  test('side column is 394 at 944 and 282 at 720', () {
    expect(threadSideColumn(944), 394);
    expect(threadSideColumn(720), 282);
    expect(threadContentColumn(944), 394);
    expect(threadContentColumn(720), 282);
  });

  test('single-side column is 302 at 390', () {
    expect(threadSingleSideColumn(390), 302);
    expect(threadContentColumn(390), 302);
  });

  test('single-side tail is 16 below 600 and 24 from 600', () {
    expect(threadSingleSideColumn(599), 599 - 72 - 16);
    expect(threadSingleSideColumn(600), 600 - 72 - 24);
    expect(threadSingleSideColumn(650), 650 - 72 - 24);
    expect(threadSingleSideColumn(719), 719 - 72 - 24);
  });

  test('single-side tail follows wide flag when thread area is under 600', () {
    expect(threadSingleSideTail(wide: true), threadWideTail);
    expect(threadSingleSideTail(wide: false), threadPhoneTail);
    expect(threadSingleSideColumn(544, wide: true), 544 - 72 - 24);
    expect(threadSingleSideColumn(544, wide: false), 544 - 72 - 16);
  });

  test('alternating starts at 720 and single-side is below that', () {
    expect(threadLayoutMode(720), ThreadLayoutMode.alternating);
    expect(threadLayoutMode(719), ThreadLayoutMode.singleSide);
  });

  test('read centre min width matches UX §2.4 desktop thread area', () {
    expect(threadReadCentreMinWidth, closeTo(944, 1));
  });
}
