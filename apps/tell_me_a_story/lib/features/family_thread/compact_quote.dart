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
            Align(
              alignment: Alignment.topLeft,
              // The 32pt mark's empty lower half must not add space under the sentence.
              heightFactor: threadCompactQuote / threadQuoteMark,
              child: Text('“', style: _compactQuoteMark),
            ),
            Expanded(
              child: Stack(
                children: [
                  const _QuoteLines(),
                  Text(
                    line,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: _compactQuoteLine,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

final _compactQuoteMark = GoogleFonts.newsreader(
  color: albumTerracotta,
  fontSize: threadQuoteMark,
  height: 1,
  fontWeight: FontWeight.w600,
);

class _QuoteLines extends StatelessWidget {
  const _QuoteLines();

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Text(
        'A\nA',
        maxLines: 2,
        style: _compactQuoteLine.copyWith(color: albumParchmentClear),
      ),
    );
  }
}

final _compactQuoteLine = GoogleFonts.literata(
  color: albumInk,
  fontSize: threadCompactQuote,
  fontStyle: FontStyle.italic,
);
