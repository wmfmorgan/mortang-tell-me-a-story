import 'package:flutter/material.dart';

import '../../core/theme/album_theme.dart';
import 'family_thread_copy.dart';

class FilterSectionArrow extends StatelessWidget {
  const FilterSectionArrow({
    super.key,
    required this.expanded,
    required this.focusNode,
    required this.onPressed,
  });

  final bool expanded;
  final FocusNode focusNode;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final label = expanded
        ? FamilyThreadCopy.collapseFilters
        : FamilyThreadCopy.expandFilters;
    return MergeSemantics(
      child: Semantics(
        expanded: expanded,
        child: ListenableBuilder(
          listenable: focusNode,
          builder: (context, _) => _face(label),
        ),
      ),
    );
  }

  Widget _face(String label) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        _ring(),
        SizedBox(
          key: const Key('filter-section-arrow'),
          width: 44,
          height: 44,
          child: IconButton(
            focusNode: focusNode,
            onPressed: onPressed,
            padding: EdgeInsets.zero,
            visualDensity: VisualDensity.compact,
            constraints: const BoxConstraints.tightFor(width: 44, height: 44),
            style: IconButton.styleFrom(
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              minimumSize: const Size(44, 44),
              foregroundColor: albumInk,
            ),
            icon: Icon(
              expanded ? Icons.chevron_left : Icons.chevron_right,
              size: 24,
              color: albumInk,
              semanticLabel: label,
            ),
          ),
        ),
      ],
    );
  }

  Widget _ring() {
    return Positioned(
      left: -4,
      right: -4,
      top: -4,
      bottom: -4,
      child: IgnorePointer(
        child: DecoratedBox(
          key: const Key('filter-section-arrow-ring'),
          decoration: ShapeDecoration(
            shape: StadiumBorder(
              side: BorderSide(
                color: focusNode.hasFocus
                    ? albumTerracotta
                    : albumBackdropClear,
                width: 2,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
