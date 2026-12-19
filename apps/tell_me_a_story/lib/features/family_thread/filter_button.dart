import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/theme/album_theme.dart';
import 'family_thread_copy.dart';

class FilterButton extends StatefulWidget {
  const FilterButton({
    super.key,
    required this.activeCount,
    this.onPressed,
    this.expanded = false,
  });

  final int activeCount;
  final VoidCallback? onPressed;
  final bool expanded;

  @override
  State<FilterButton> createState() => _FilterButtonState();
}

class _FilterButtonState extends State<FilterButton> {
  final _node = FocusNode();
  var _hover = false;
  var _pressed = false;

  @override
  void initState() {
    super.initState();
    _node.addListener(_changed);
  }

  @override
  void dispose() {
    _node.removeListener(_changed);
    _node.dispose();
    super.dispose();
  }

  void _changed() => setState(() {});

  @override
  Widget build(BuildContext context) {
    final label = FamilyThreadCopy.filtersButton(widget.activeCount);
    return Semantics(
      button: true,
      enabled: widget.onPressed != null,
      focused: _node.hasFocus,
      expanded: widget.expanded,
      label: label,
      onTap: widget.onPressed,
      child: ExcludeSemantics(child: _ring(label)),
    );
  }

  Widget _ring(String label) {
    return Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.center,
      children: [
        Positioned(
          left: -4,
          right: -4,
          top: -4,
          bottom: -4,
          child: IgnorePointer(
            child: Container(
              key: const Key('filters-pill-ring'),
              decoration: ShapeDecoration(
                shape: StadiumBorder(
                  side: BorderSide(
                    color: _node.hasFocus
                        ? albumTerracotta
                        : albumBackdropClear,
                    width: 2,
                  ),
                ),
              ),
            ),
          ),
        ),
        MouseRegion(
          onEnter: (_) => setState(() => _hover = true),
          onExit: (_) => setState(() => _hover = false),
          child: _pill(label),
        ),
      ],
    );
  }

  Widget _pill(String label) {
    final active = widget.activeCount >= 1;
    return Material(
      key: const Key('filters-pill'),
      color: _fill(active),
      shape: StadiumBorder(
        side: BorderSide(color: active ? albumSage : albumPillBorder, width: 1),
      ),
      child: InkWell(
        focusNode: _node,
        customBorder: const StadiumBorder(),
        splashFactory: NoSplash.splashFactory,
        hoverColor: albumBackdropClear,
        highlightColor: albumBackdropClear,
        focusColor: albumBackdropClear,
        onHighlightChanged: (pressed) => setState(() => _pressed = pressed),
        onTap: widget.onPressed,
        child: _content(label),
      ),
    );
  }

  Widget _content(String label) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.tune, size: 20, color: albumInk),
            const SizedBox(width: 8),
            Text(
              label,
              style: GoogleFonts.sourceSans3(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: albumInk,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Color _fill(bool active) {
    if (active) return sageTint;
    if (_hover || _pressed) return albumPaleRose;
    return albumPillFill;
  }
}
