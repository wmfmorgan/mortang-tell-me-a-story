import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

void main() {
  test('album faces load from assets when runtime fetching is off', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final gaps = await _bundleGaps();
    expect(gaps, isEmpty, reason: gaps.join('\n'));

    GoogleFonts.config.allowRuntimeFetching = false;
    expect(GoogleFonts.config.allowRuntimeFetching, isFalse);
    for (final face in _usedFaces()) {
      _requestFace(face);
    }
    await GoogleFonts.pendingFonts();
  });
}

Future<List<String>> _bundleGaps() async {
  final gaps = <String>[];
  final mainSource = File('lib/main.dart').readAsStringSync();
  final flagAt = mainSource.indexOf(
    'GoogleFonts.config.allowRuntimeFetching = false',
  );
  final runAppAt = mainSource.indexOf('runApp(');
  final fontsAt = mainSource.indexOf('await loadAlbumFonts()');
  if (flagAt < 0 || runAppAt < 0 || flagAt > runAppAt) {
    gaps.add(
      'main() must set GoogleFonts.config.allowRuntimeFetching = false before runApp',
    );
  }
  if (fontsAt < 0 || runAppAt < 0 || fontsAt > runAppAt) {
    gaps.add('main() must await loadAlbumFonts() before runApp');
  }

  final assets = (await AssetManifest.loadFromAssetBundle(rootBundle))
      .listAssets();
  if (!assets.contains('assets/google_fonts/OFL.txt')) {
    gaps.add('assets/google_fonts/OFL.txt is not declared');
  }
  for (final asset in assets) {
    if (!asset.startsWith('assets/google_fonts/')) continue;
    final name = asset.split('/').last;
    if (name.startsWith('Roboto') || name.startsWith('Noto')) {
      gaps.add('engine fallback must stay on runtime fetch: $asset');
    }
  }
  for (final face in _usedFaces()) {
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

void _requestFace(({String family, int weight, bool italic}) face) {
  final weight = FontWeight.values[(face.weight ~/ 100) - 1];
  final style = face.italic ? FontStyle.italic : FontStyle.normal;
  switch (face.family) {
    case 'Newsreader':
      GoogleFonts.newsreader(fontWeight: weight, fontStyle: style);
    case 'Literata':
      GoogleFonts.literata(fontWeight: weight, fontStyle: style);
    case 'SourceSans3':
      GoogleFonts.sourceSans3(fontWeight: weight, fontStyle: style);
    default:
      throw StateError('unknown family ${face.family}');
  }
}
