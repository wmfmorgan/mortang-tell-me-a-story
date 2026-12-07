import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:tell_me_a_story/core/theme/album_theme.dart';

void main() {
  test(
    'a font load that does not finish does not hold startup past the bound',
    () async {
      expect(albumFontStartupBound, const Duration(seconds: 3));
      final applied = Completer<void>();
      final release = Completer<void>();
      const bound = Duration(milliseconds: 40);
      final watch = Stopwatch()..start();

      await loadAlbumFontsBeforeFirstFrame(
        load: () => release.future.whenComplete(applied.complete),
        bound: bound,
      );

      expect(
        watch.elapsed,
        lessThan(bound + const Duration(milliseconds: 500)),
      );
      expect(applied.isCompleted, isFalse);

      release.complete();
      await applied.future;
    },
    timeout: const Timeout(Duration(seconds: 2)),
  );

  test(
    'a font load that throws does not hold startup past the bound',
    () async {
      final watch = Stopwatch()..start();

      await loadAlbumFontsBeforeFirstFrame(
        load: () async {
          throw Exception('font fetch failed');
        },
        bound: const Duration(seconds: 3),
      );

      expect(watch.elapsed, lessThan(const Duration(milliseconds: 500)));
    },
    timeout: const Timeout(Duration(seconds: 2)),
  );
}
