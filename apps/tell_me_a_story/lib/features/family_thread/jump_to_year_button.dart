import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/theme/album_theme.dart';
import 'family_thread_copy.dart';

class JumpToYearButton extends StatelessWidget {
  const JumpToYearButton({super.key, required this.focusNode, this.onPressed});

  final FocusNode focusNode;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    final ink = enabled ? albumMossInk : albumInkDim;
    return Semantics(
      button: true,
      enabled: enabled,
      label: FamilyThreadCopy.jumpToYear,
      child: Tooltip(
        message: FamilyThreadCopy.jumpToYear,
        child: ListenableBuilder(
          listenable: focusNode,
          builder: (context, _) => _control(ink),
        ),
      ),
    );
  }

  Widget _control(Color ink) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned(
          left: -4,
          right: -4,
          top: -4,
          bottom: -4,
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: focusNode.hasFocus
                      ? albumTerracotta
                      : albumBackdropClear,
                  width: 2,
                ),
              ),
            ),
          ),
        ),
        Material(
          type: MaterialType.transparency,
          child: InkWell(
            focusNode: focusNode,
            onTap: onPressed,
            child: SizedBox(width: 44, height: 44, child: _face(ink)),
          ),
        ),
      ],
    );
  }

  Widget _face(Color ink) {
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.calendar_today_outlined, size: 16, color: ink),
          ExcludeSemantics(
            child: Text(
              FamilyThreadCopy.jumpYearLabel,
              maxLines: 1,
              softWrap: false,
              style: GoogleFonts.sourceSans3(fontSize: 11, color: ink),
            ),
          ),
        ],
      ),
    );
  }
}
