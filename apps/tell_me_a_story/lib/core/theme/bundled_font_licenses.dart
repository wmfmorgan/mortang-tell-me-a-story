import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Registers SIL OFL entries for bundled Newsreader, Literata, and Source Sans 3.
void registerBundledFontLicenses() {
  for (final entry in _bundledFontLicenseAssets) {
    LicenseRegistry.addLicense(() async* {
      final text = await rootBundle.loadString(entry.assetPath);
      yield LicenseEntryWithLineBreaks(entry.families, text);
    });
  }
}

const _bundledFontLicenseAssets = <({List<String> families, String assetPath})>[
  (
    families: ['Newsreader'],
    assetPath: 'assets/google_fonts/OFL-Newsreader.txt',
  ),
  (families: ['Literata'], assetPath: 'assets/google_fonts/OFL-Literata.txt'),
  (
    families: ['Source Sans 3', 'SourceSans3'],
    assetPath: 'assets/google_fonts/OFL-SourceSans3.txt',
  ),
];
