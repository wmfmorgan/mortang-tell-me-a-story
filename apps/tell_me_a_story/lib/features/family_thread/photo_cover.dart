import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/album_theme.dart';
import '../../data/photos_api.dart';
import '../../data/stories_api.dart';
import 'family_thread_copy.dart';
import 'quote_card.dart';
import 'thread_photo.dart';
import 'thread_photo_cache.dart';
import 'thread_row_metrics.dart';

class PhotoCover extends StatelessWidget {
  const PhotoCover({
    super.key,
    required this.story,
    required this.photos,
    required this.cache,
    required this.line,
    this.onQuote,
    this.layoutHeight,
    this.maxWidth,
  });

  final Story story;
  final PhotosGateway Function() photos;
  final ThreadPhotoCache cache;
  final String line;
  final ValueChanged<bool>? onQuote;
  final double? layoutHeight;
  final double? maxWidth;

  @override
  Widget build(BuildContext context) {
    final alt = FamilyThreadCopy.photoAlt(story.title ?? '');
    return Semantics(
      label: alt.isEmpty ? null : alt,
      excludeSemantics: true,
      child: _frame(),
    );
  }

  Widget _frame() {
    final height = layoutHeight;
    if (height == null) {
      return LayoutBuilder(
        builder: (context, constraints) {
          return AspectRatio(
            aspectRatio: threadPhotoAspect,
            child: _print(constraints.maxWidth),
          );
        },
      );
    }
    final width = math.min(
      maxWidth ?? height * threadPhotoAspect,
      height * threadPhotoAspect,
    );
    return SizedBox(
      height: height,
      width: maxWidth,
      child: Center(
        child: SizedBox(width: width, height: height, child: _print(width)),
      ),
    );
  }

  Widget _print(double width) {
    return ClipRRect(
      borderRadius: const BorderRadius.vertical(
        top: Radius.circular(albumCardRadius),
      ),
      child: ThreadPhoto(
        photos: photos(),
        cache: cache,
        path: story.photoPaths.first,
        editVersion: threadPhotoVersion(story, 0),
        displayPx: width.round(),
        fallback: (_) => _CoverQuote(line: line, onQuote: onQuote),
      ),
    );
  }
}

class _CoverQuote extends StatefulWidget {
  const _CoverQuote({required this.line, this.onQuote});

  final String line;
  final ValueChanged<bool>? onQuote;

  @override
  State<_CoverQuote> createState() => _CoverQuoteState();
}

class _CoverQuoteState extends State<_CoverQuote> {
  @override
  void initState() {
    super.initState();
    _report(true);
  }

  @override
  void dispose() {
    _report(false);
    super.dispose();
  }

  void _report(bool showing) {
    final report = widget.onQuote;
    if (report == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) => report(showing));
  }

  @override
  Widget build(BuildContext context) {
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: QuoteCard(line: widget.line),
    );
  }
}
