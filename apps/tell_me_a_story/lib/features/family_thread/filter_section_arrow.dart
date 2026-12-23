import 'package:flutter/material.dart';

import '../../core/theme/album_theme.dart';
import 'family_thread_copy.dart';

class FilterSectionArrow extends StatefulWidget {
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
  State<FilterSectionArrow> createState() => _FilterSectionArrowState();
}

class _FilterSectionArrowState extends State<FilterSectionArrow> {
  @override
  void initState() {
    super.initState();
    widget.focusNode.addListener(_changed);
  }

  @override
  void dispose() {
    widget.focusNode.removeListener(_changed);
    super.dispose();
  }

  void _changed() => setState(() {});

  @override
  Widget build(BuildContext context) {
    final label = widget.expanded
        ? FamilyThreadCopy.collapseFilters
        : FamilyThreadCopy.expandFilters;
    return Semantics(
      button: true,
      expanded: widget.expanded,
      label: label,
      child: ExcludeSemantics(child: _face(label)),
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
            focusNode: widget.focusNode,
            onPressed: widget.onPressed,
            padding: EdgeInsets.zero,
            visualDensity: VisualDensity.compact,
            constraints: const BoxConstraints.tightFor(width: 44, height: 44),
            style: IconButton.styleFrom(
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              minimumSize: const Size(44, 44),
              foregroundColor: albumInk,
            ),
            icon: Icon(
              widget.expanded ? Icons.chevron_left : Icons.chevron_right,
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
                color: widget.focusNode.hasFocus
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
