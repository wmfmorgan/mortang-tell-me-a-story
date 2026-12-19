import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/theme/album_theme.dart';
import 'story_card.dart';

/// Year label on the thread spine. UX §2.3.
class YearChip extends StatelessWidget {
  const YearChip({
    super.key,
    required this.year,
    required this.focused,
    this.onTap,
  });

  static const double focusedHeight = 28;
  static const double unfocusedHeight = 24;

  final int year;
  final bool focused;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    return ExcludeSemantics(child: threadMarkerTap(_chip(reduced), onTap));
  }

  Widget _chip(bool reduced) {
    return AnimatedContainer(
      duration: reduced ? Duration.zero : const Duration(milliseconds: 150),
      constraints: BoxConstraints(minHeight: focused ? 28 : 24),
      padding: EdgeInsets.symmetric(
        horizontal: focused ? 10 : 8,
        vertical: focused ? 7.5 : 5,
      ),
      decoration: BoxDecoration(
        color: focused ? albumTerracotta : albumParchment,
        borderRadius: BorderRadius.circular(999),
        border: focused ? null : Border.all(color: albumPillBorder, width: 1),
      ),
      child: Text(
        '$year',
        maxLines: 1,
        softWrap: false,
        style: GoogleFonts.sourceSans3(
          fontSize: focused ? 13 : 12,
          fontWeight: focused ? FontWeight.w700 : FontWeight.w600,
          color: focused ? albumWhite : albumInkDim,
          height: 1,
        ),
      ),
    );
  }
}
