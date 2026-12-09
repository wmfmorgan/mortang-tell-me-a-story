import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:tell_me_a_story/core/theme/album_theme.dart';

void main() {
  test('used album faces are listed and declared as assets', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final gaps = await _bundleGaps();
    expect(gaps, isEmpty, reason: gaps.join('\n'));
  });

  testWidgets('bundled album faces load with runtime fetching disabled', (
    tester,
  ) async {
    GoogleFonts.config.allowRuntimeFetching = false;
    await loadAlbumFonts();
    await tester.pumpWidget(
      MaterialApp(home: Text('Album', style: GoogleFonts.newsreader())),
    );
    expect(find.text('Album'), findsOneWidget);
  });
}

Future<List<String>> _bundleGaps() async {
  final gaps = <String>[];
  final assets = (await AssetManifest.loadFromAssetBundle(rootBundle))
      .listAssets();
  for (final path in const [
    'assets/google_fonts/OFL-Newsreader.txt',
    'assets/google_fonts/OFL-Literata.txt',
    'assets/google_fonts/OFL-SourceSans3.txt',
  ]) {
    if (!assets.contains(path)) {
      gaps.add('$path is not declared');
    }
  }
  for (final asset in assets) {
    if (!asset.startsWith('assets/google_fonts/')) continue;
    final name = asset.split('/').last;
    if (name.startsWith('Roboto') || name.startsWith('Noto')) {
      gaps.add('engine fallback must stay on runtime fetch: $asset');
    }
  }
  final bundled = {
    for (final face in albumFaces)
      (
        family: face.family.fontFamily,
        weight: face.weight,
        italic: face.italic,
      ),
  };
  for (final face in _usedFaces()) {
    if (!bundled.contains(face)) {
      gaps.add(
        'not in albumFaces: ${face.family} ${face.weight} italic=${face.italic}',
      );
    }
    final path = 'assets/google_fonts/${_fileName(face)}';
    if (!assets.contains(path)) gaps.add('missing $path');
  }
  return gaps;
}

Set<({String family, int weight, bool italic})> _usedFaces() {
  final faces = <({String family, int weight, bool italic})>{};
  final call = RegExp(r'GoogleFonts\.(newsreader|literata|sourceSans3)\(');
  for (final entity in Directory('lib').listSync(recursive: true)) {
    if (entity is! File || !entity.path.endsWith('.dart')) continue;
    final text = entity.readAsStringSync();
    for (final match in call.allMatches(text)) {
      faces.addAll(_facesInCall(match.group(1)!, _args(text, match.end)));
    }
  }
  return faces;
}

Set<({String family, int weight, bool italic})> _facesInCall(
  String method,
  String args,
) {
  const family = {
    'newsreader': 'Newsreader',
    'literata': 'Literata',
    'sourceSans3': 'SourceSans3',
  };
  final weights = RegExp(r'FontWeight\.(w\d+|bold|normal)')
      .allMatches(args)
      .map((match) => _weightValue(match.group(1)!))
      .toSet();
  if (weights.isEmpty) weights.add(400);
  final italic = args.contains('FontStyle.italic');
  return {
    for (final weight in weights)
      (family: family[method]!, weight: weight, italic: italic),
  };
}

int _weightValue(String token) {
  if (token == 'bold') return 700;
  if (token == 'normal') return 400;
  return int.parse(token.substring(1));
}

String _args(String text, int openParen) {
  var depth = 0;
  final end = text.length;
  for (var i = openParen - 1; i < end; i++) {
    final char = text[i];
    if (char == '(') depth++;
    if (char == ')' && --depth == 0) return text.substring(openParen, i);
  }
  return text.substring(openParen);
}

String _fileName(({String family, int weight, bool italic}) face) {
  const parts = {
    100: 'Thin',
    200: 'ExtraLight',
    300: 'Light',
    400: 'Regular',
    500: 'Medium',
    600: 'SemiBold',
    700: 'Bold',
    800: 'ExtraBold',
    900: 'Black',
  };
  final prefix = parts[face.weight]!;
  final variant = prefix == 'Regular'
      ? (face.italic ? 'Italic' : 'Regular')
      : '$prefix${face.italic ? 'Italic' : ''}';
  return '${face.family}-$variant.ttf';
}
