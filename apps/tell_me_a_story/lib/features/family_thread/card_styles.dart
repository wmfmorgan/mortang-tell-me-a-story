import 'package:flutter/widgets.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/theme/album_theme.dart';
import 'thread_row_metrics.dart';

TextStyle cardPhotoCountStyle() {
  return GoogleFonts.sourceSans3(fontSize: threadChipLabel, color: albumInkDim);
}

const cardDivider = ColoredBox(
  color: albumPillBorder,
  child: SizedBox(height: threadDivider),
);
