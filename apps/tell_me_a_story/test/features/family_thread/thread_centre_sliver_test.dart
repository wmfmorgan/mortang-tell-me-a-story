import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tell_me_a_story/features/family_thread/thread_centre_sliver.dart';

const _centerKey = ValueKey<String>('centre');

void main() {
  testWidgets(
    'off-screen centred row height delta does not repeat scrollOffsetCorrection',
    (tester) async {
      _bindWindow(tester, const Size(800, 800));
      final scroll = ScrollController();
      var viewportHeight = 664.0;
      var centreHeight = 608.8;
      const generation = 1;

      await _pumpCentreHarness(
        tester,
        scroll: scroll,
        viewportHeight: viewportHeight,
        centreHeight: centreHeight,
        generation: generation,
      );
      expect(
        tester.getSize(find.byType(CustomScrollView)).height,
        viewportHeight,
      );

      expect(scroll.hasClients, isTrue);
      scroll.jumpTo(scroll.position.minScrollExtent);
      await tester.pumpAndSettle();

      viewportHeight = 608;
      centreHeight = 583.6;
      await _pumpCentreHarness(
        tester,
        scroll: scroll,
        viewportHeight: viewportHeight,
        centreHeight: centreHeight,
        generation: generation,
      );
      expect(tester.getSize(find.byType(CustomScrollView)).height, 608);

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));

      final position = scroll.position;
      expect(
        position.pixels,
        greaterThanOrEqualTo(position.minScrollExtent - 0.5),
      );
      expect(
        position.pixels,
        lessThanOrEqualTo(position.maxScrollExtent + 0.5),
      );
    },
  );

  testWidgets(
    'off-screen generation arm records target without scrollOffsetCorrection',
    (tester) async {
      _bindWindow(tester, const Size(800, 800));
      final scroll = ScrollController();
      var generation = 0;

      await _pumpCentreHarness(
        tester,
        scroll: scroll,
        viewportHeight: 608,
        centreHeight: 583.6,
        generation: generation,
      );
      scroll.jumpTo(scroll.position.minScrollExtent);
      await tester.pumpAndSettle();

      generation = 1;
      await _pumpCentreHarness(
        tester,
        scroll: scroll,
        viewportHeight: 608,
        centreHeight: 583.6,
        generation: generation,
      );
      await tester.pump();
      expect(scroll.position.pixels, scroll.position.minScrollExtent);
    },
  );
}

Future<void> _pumpCentreHarness(
  WidgetTester tester, {
  required ScrollController scroll,
  required double viewportHeight,
  required double centreHeight,
  required int generation,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Align(
        alignment: Alignment.topCenter,
        child: SizedBox(
          height: viewportHeight,
          child: CustomScrollView(
            controller: scroll,
            center: _centerKey,
            anchor: 0.5,
            slivers: [
              const SliverToBoxAdapter(child: SizedBox(height: 120)),
              SliverToBoxAdapter(
                child: SizedBox(
                  height: 2400,
                  child: ColoredBox(color: Colors.blue.shade100),
                ),
              ),
              ThreadCentreSliver(
                key: _centerKey,
                generation: generation,
                focused: true,
                deltas: true,
                alignOversizeTop: true,
                child: SizedBox(
                  height: centreHeight,
                  child: ColoredBox(color: Colors.grey.shade300),
                ),
              ),
              const SliverToBoxAdapter(child: SizedBox(height: 2400)),
            ],
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void _bindWindow(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}
