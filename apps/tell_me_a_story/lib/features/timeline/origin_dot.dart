import 'package:flutter/material.dart';

import '../../core/theme/album_theme.dart';

const _calloutStroke = 2.0;
const _calloutDotGap = 2.0;
const _farDotDiameter = 12.0;
const _farDotHighlightedDiameter = 14.0;

/// Moss ring for an origin story that has no callout of its own.
class OriginDot extends StatelessWidget {
  const OriginDot({super.key, required this.highlighted, required this.child});

  final bool highlighted;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final diameter = highlighted ? _farDotHighlightedDiameter : _farDotDiameter;
    final ring = diameter + 2 * _calloutDotGap + 2 * _calloutStroke;
    return Stack(
      alignment: Alignment.center,
      clipBehavior: Clip.none,
      children: [
        IgnorePointer(
          child: Container(
            width: ring,
            height: ring,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: branchMoss, width: _calloutStroke),
            ),
          ),
        ),
        child,
      ],
    );
  }
}
