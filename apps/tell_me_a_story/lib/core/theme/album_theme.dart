import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Memory Album tokens (Impl Spec §15 M4.5 / UXD DESIGN.md).
const albumParchment = Color(0xFFFBF7F2);
const albumParchmentClear = Color(0x00FBF7F2);
const albumModalScrim = Color(0x661C140C);
const albumModalBorder = Color(0xFFE6DCD1);
const albumPillFill = Color(0xFFF6F1EB);
const albumPillBorder = Color(0xFFE7DECE);
const albumTerracotta = Color(0xFF8B5E4B);
const albumSage = Color(0xFF7A8B74);
const sageTint = Color(0xFFE1E5DD);
const branchMoss = Color(0xFF5B7F3A);
const albumInk = Color(0xFF2C2416);
const albumInkFaint = Color(0x332C2416);
const albumInkDim = Color(0xB32C2416);

/// Eligible dial-scrubber labels only (UX §6.1c). Bill approved 2026-11-25.
const albumMossInk = Color(0xFF4A6A2F);
const albumDialogSurface = Color(0xFFFFF8F6);
const albumBackdropClear = Colors.transparent;
const albumBlush = Color(0xFFF5DED6);
const albumBlushWash = Color.fromRGBO(0xF5, 0xDE, 0xD6, 0.3);
const albumPaleRose = Color(0xFFF5ECE9);
const albumWhite = Color(0xFFFFFFFF);

const albumCardRadius = 12.0;

enum AlbumFontFamily {
  newsreader('Newsreader'),
  literata('Literata'),
  sourceSans3('SourceSans3');

  const AlbumFontFamily(this.fontFamily);
  final String fontFamily;
}

typedef AlbumFace = ({AlbumFontFamily family, int weight, bool italic});

const albumFaces = <AlbumFace>[
  (family: AlbumFontFamily.newsreader, weight: 400, italic: false),
  (family: AlbumFontFamily.newsreader, weight: 400, italic: true),
  (family: AlbumFontFamily.newsreader, weight: 500, italic: false),
  (family: AlbumFontFamily.newsreader, weight: 600, italic: false),
  (family: AlbumFontFamily.newsreader, weight: 700, italic: false),
  (family: AlbumFontFamily.newsreader, weight: 700, italic: true),
  (family: AlbumFontFamily.literata, weight: 300, italic: false),
  (family: AlbumFontFamily.literata, weight: 400, italic: false),
  (family: AlbumFontFamily.literata, weight: 400, italic: true),
  (family: AlbumFontFamily.literata, weight: 500, italic: false),
  (family: AlbumFontFamily.literata, weight: 600, italic: false),
  (family: AlbumFontFamily.sourceSans3, weight: 400, italic: false),
  (family: AlbumFontFamily.sourceSans3, weight: 400, italic: true),
  (family: AlbumFontFamily.sourceSans3, weight: 500, italic: false),
  (family: AlbumFontFamily.sourceSans3, weight: 600, italic: false),
  (family: AlbumFontFamily.sourceSans3, weight: 700, italic: false),
];

/// Loads every bundled album face. Call after the binding is up, and await
/// the result before the first frame so text measurement matches the glyphs.
Future<void> loadAlbumFonts() async {
  GoogleFonts.config.allowRuntimeFetching = false;
  for (final face in albumFaces) {
    _loadAlbumFace(face);
  }
  await GoogleFonts.pendingFonts();
}

/// How long startup waits for bundled album faces before showing the app.
const albumFontStartupBound = Duration(seconds: 3);

/// Waits for [load] (the bundled album faces by default) so the first frame
/// can measure real glyphs, but no longer than [bound]. A hang, a thrown
/// [Exception], or any [FlutterError] (such as a missing face file from the
/// asset bundle) does not block past that. A programmer [Error] still propagates.
/// [load] is not cancelled, so faces that finish later still apply.
Future<void> loadAlbumFontsBeforeFirstFrame({
  Future<void> Function()? load,
  Duration bound = albumFontStartupBound,
}) {
  return (load ?? loadAlbumFonts)()
      .timeout(
        bound,
        onTimeout: () => _logAlbumFontStartup(
          TimeoutException('bundled album fonts', bound),
          StackTrace.current,
        ),
      )
      .catchError(
        (Object e, StackTrace s) => _logAlbumFontStartup(e, s),
        test: (e) => e is Exception || e is FlutterError,
      );
}

void _logAlbumFontStartup(Object error, StackTrace stackTrace) {
  if (!kDebugMode) return;
  debugPrint('Album fonts did not finish before startup: $error\n$stackTrace');
}

void _loadAlbumFace(AlbumFace face) {
  final weight = FontWeight.values[(face.weight ~/ 100) - 1];
  final style = face.italic ? FontStyle.italic : FontStyle.normal;
  switch (face.family) {
    case AlbumFontFamily.newsreader:
      GoogleFonts.newsreader(fontWeight: weight, fontStyle: style);
    case AlbumFontFamily.literata:
      GoogleFonts.literata(fontWeight: weight, fontStyle: style);
    case AlbumFontFamily.sourceSans3:
      GoogleFonts.sourceSans3(fontWeight: weight, fontStyle: style);
  }
}

ColorScheme albumColorScheme() {
  return const ColorScheme.light(
    primary: albumTerracotta,
    onPrimary: albumParchment,
    secondary: albumSage,
    onSecondary: albumParchment,
    tertiary: albumSage,
    onTertiary: albumParchment,
    surface: albumParchment,
    onSurface: albumInk,
    error: albumTerracotta,
    onError: albumParchment,
  );
}

ThemeData albumTheme() {
  final colorScheme = albumColorScheme();

  final textTheme = TextTheme(
    headlineLarge: GoogleFonts.newsreader(
      color: albumInk,
      fontWeight: FontWeight.w600,
    ),
    headlineMedium: GoogleFonts.newsreader(
      color: albumInk,
      fontWeight: FontWeight.w600,
    ),
    headlineSmall: GoogleFonts.newsreader(
      color: albumInk,
      fontWeight: FontWeight.w600,
    ),
    titleLarge: GoogleFonts.newsreader(
      color: albumInk,
      fontWeight: FontWeight.w600,
    ),
    titleMedium: GoogleFonts.newsreader(
      color: albumInk,
      fontWeight: FontWeight.w600,
    ),
    titleSmall: GoogleFonts.sourceSans3(
      color: albumInk,
      fontWeight: FontWeight.w600,
    ),
    bodyLarge: GoogleFonts.literata(color: albumInk),
    bodyMedium: GoogleFonts.literata(color: albumInk),
    bodySmall: GoogleFonts.literata(color: albumInk),
    labelLarge: GoogleFonts.sourceSans3(color: albumInk),
    labelMedium: GoogleFonts.sourceSans3(color: albumInk),
    labelSmall: GoogleFonts.sourceSans3(color: albumInk),
  );

  return ThemeData(
    useMaterial3: true,
    colorScheme: colorScheme,
    scaffoldBackgroundColor: albumParchment,
    canvasColor: albumParchment,
    textTheme: textTheme,
    appBarTheme: AppBarTheme(
      backgroundColor: albumParchment,
      foregroundColor: albumInk,
      elevation: 0,
      titleTextStyle: GoogleFonts.newsreader(
        color: albumInk,
        fontSize: 22,
        fontWeight: FontWeight.w600,
      ),
    ),
    cardTheme: CardThemeData(
      color: albumParchment,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(albumCardRadius),
        side: BorderSide(color: albumSage.withValues(alpha: 0.45)),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: albumParchment,
      selectedColor: albumSage.withValues(alpha: 0.35),
      labelStyle: GoogleFonts.sourceSans3(color: albumInk),
      side: BorderSide(color: albumSage.withValues(alpha: 0.5)),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: albumTerracotta,
        foregroundColor: albumParchment,
        minimumSize: const Size(48, 48),
        textStyle: GoogleFonts.sourceSans3(fontWeight: FontWeight.w600),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: albumInk,
        minimumSize: const Size(48, 40),
        textStyle: GoogleFonts.sourceSans3(fontWeight: FontWeight.w600),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: albumInk,
        minimumSize: const Size(48, 48),
        side: const BorderSide(color: albumSage),
        textStyle: GoogleFonts.sourceSans3(fontWeight: FontWeight.w600),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: albumParchment,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: albumParchment,
      labelStyle: GoogleFonts.sourceSans3(color: albumInk),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: albumSage.withValues(alpha: 0.6)),
      ),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: albumParchment,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(12)),
      ),
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: albumTerracotta,
    ),
  );
}
