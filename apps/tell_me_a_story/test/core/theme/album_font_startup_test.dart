import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tell_me_a_story/core/theme/album_theme.dart';

void main() {
  test(
    'a font load that does not finish does not hold startup past the bound',
    () async {
      final applied = Completer<void>();
      final release = Completer<void>();

      await loadAlbumFontsBeforeFirstFrame(
        load: () => release.future.whenComplete(applied.complete),
        bound: const Duration(milliseconds: 40),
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
      await loadAlbumFontsBeforeFirstFrame(
        load: () async {
          throw Exception('font fetch failed');
        },
        bound: const Duration(seconds: 3),
      );
    },
    timeout: const Timeout(Duration(seconds: 2)),
  );

  test('a font load that throws an Error is rethrown', () async {
    await expectLater(
      loadAlbumFontsBeforeFirstFrame(load: () async => throw StateError('bug')),
      throwsStateError,
    );
  });

  test(
    'a missing font file does not hold startup',
    () async {
      await loadAlbumFontsBeforeFirstFrame(
        load: () async {
          throw FlutterError(
            'Unable to load asset: "assets/google_fonts/Literata-Regular.ttf".',
          );
        },
        bound: const Duration(seconds: 3),
      );
    },
    timeout: const Timeout(Duration(seconds: 2)),
  );
}
