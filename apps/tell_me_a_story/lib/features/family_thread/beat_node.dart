import 'package:flutter/widgets.dart';

import '../../core/theme/album_theme.dart';
import 'story_card.dart';

/// Overview marker on the thread spine. UX §2.3.
class BeatNode extends StatelessWidget {
  const BeatNode({super.key, required this.focused, this.onTap});

  final bool focused;
  final VoidCallback? onTap;

  static const double diameter = 12;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: threadMarkerTap(
        SizedBox.square(
          dimension: diameter,
          child: DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: focused ? albumTerracotta : albumPillFill,
              border: focused
                  ? null
                  : Border.all(color: albumInkFaint, width: 1.5),
            ),
          ),
        ),
        onTap,
      ),
    );
  }
}
