import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tell_me_a_story/features/family_thread/thread_centre_sliver.dart';

/// Reproduces UX trace: scrolled to top, viewport shrinks, off-screen centre row
/// height drops (~608.8 → 583.6) and an unfixed sliver emits repeated corrections.
const _centerKey = ValueKey<String>('centre');

void main() {
  testWidgets(
    'off-screen centred row height delta does not repeat scrollOffsetCorrection',
    (tester) async {
      final scroll = ScrollController();
      var viewportHeight = 664.0;
      var centreHeight = 608.8;
      const generation = 1;

      Future<void> pumpHarness() async {
        await tester.pumpWidget(
          MaterialApp(
            home: StatefulBuilder(
              builder: (context, setState) {
                return SizedBox(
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
                );
              },
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      await pumpHarness();
      expect(scroll.hasClients, isTrue);
      scroll.jumpTo(scroll.position.minScrollExtent);
      await tester.pumpAndSettle();

      // Chip row appears: viewport 664 → 608, centre row shrinks (trace values).
      viewportHeight = 608;
      centreHeight = 583.6;
      await tester.pumpWidget(
        MaterialApp(
          home: StatefulBuilder(
            builder: (context, setState) {
              return SizedBox(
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
              );
            },
          ),
        ),
      );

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
      final scroll = ScrollController();
      var generation = 0;

      Future<void> pumpHarness() async {
        await tester.pumpWidget(
          MaterialApp(
            home: SizedBox(
              height: 608,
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
                    child: const SizedBox(
                      height: 583.6,
                      child: ColoredBox(color: Colors.grey),
                    ),
                  ),
                  const SliverToBoxAdapter(child: SizedBox(height: 2400)),
                ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      await pumpHarness();
      scroll.jumpTo(scroll.position.minScrollExtent);
      await tester.pumpAndSettle();

      generation = 1;
      await pumpHarness();
      await tester.pump();
      expect(scroll.position.pixels, scroll.position.minScrollExtent);
    },
  );
}
