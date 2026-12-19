import 'package:flutter/material.dart';

import '../../core/theme/album_theme.dart';

/// 1px line from a year chip toward its medallion or card. UX §2.3.
class ChipConnector extends StatelessWidget {
  const ChipConnector({super.key, required this.width, required this.focused});

  final double width;
  final bool focused;

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    return IgnorePointer(
      child: ExcludeSemantics(
        child: SizedBox(
          width: width,
          height: 1,
          child: AnimatedContainer(
            duration: reduced
                ? Duration.zero
                : const Duration(milliseconds: 150),
            decoration: BoxDecoration(
              color: focused ? albumTerracotta : albumPillBorder,
            ),
          ),
        ),
      ),
    );
  }
}
