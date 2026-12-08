import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/theme/album_theme.dart';
import 'thread_row_metrics.dart';

/// Read compact quote. Decorative, like Browse art: the card label speaks.
class CompactQuote extends StatelessWidget {
  const CompactQuote({super.key, required this.line});

  final String line;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Padding(
        key: const Key('compact-quote'),
        padding: const EdgeInsets.all(threadBodyPad),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _mark(context),
            const SizedBox(width: 4),
            Expanded(child: _line()),
          ],
        ),
      ),
    );
  }

  /// The 32pt mark paints in full. Its slot stays one sentence-line tall.
  Widget _mark(BuildContext context) {
    final width = _markWidth(context);
    return SizedBox(
      width: width,
      height: threadCompactQuote,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            top: 0,
            left: 0,
            child: Text('“', style: _compactQuoteMark),
          ),
        ],
      ),
    );
  }

  double _markWidth(BuildContext context) {
    final painter = TextPainter(
      text: TextSpan(text: '“', style: _compactQuoteMark),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    final width = painter.width;
    painter.dispose();
    return width;
  }

  Widget _line() {
    return Text(
      line,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: _compactQuoteLine,
    );
  }
}

final _compactQuoteMark = GoogleFonts.newsreader(
  color: albumTerracotta,
  fontSize: threadQuoteMark,
  height: 1,
  fontWeight: FontWeight.w600,
);

final _compactQuoteLine = GoogleFonts.literata(
  color: albumInk,
  fontSize: threadCompactQuote,
  fontStyle: FontStyle.italic,
);
