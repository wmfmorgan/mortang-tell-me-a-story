import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/theme/album_theme.dart';
import '../../data/photos_api.dart';
import '../../data/stories_api.dart';
import '../stories/story_date.dart';
import 'card_chips.dart';
import 'compact_quote.dart';
import 'family_thread_copy.dart';
import 'quote_card.dart';
import 'thread_photo.dart';
import 'thread_photo_cache.dart';
import 'thread_row_metrics.dart';

/// Decode width for a 400-wide strip on a 2x screen.
const _stripDecodePx = 800;

/// Unfocused Read card. UX §2.4 compact card.
class CompactCard extends StatelessWidget {
  const CompactCard({
    super.key,
    required this.story,
    required this.ink,
    required this.columnWidth,
    this.singleSide = false,
    this.distance = 0,
    this.photos,
    this.cache,
  });

  final Story story;
  final Color ink;
  final double columnWidth;
  final bool singleSide;
  final int distance;
  final PhotosGateway Function()? photos;
  final ThreadPhotoCache? cache;

  @override
  Widget build(BuildContext context) {
    final width = _cardWidth(columnWidth, singleSide: singleSide);
    final radius = BorderRadius.circular(albumCardRadius);
    return _CompactSlot(
      width: width,
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(color: albumParchment, borderRadius: radius),
        foregroundDecoration: BoxDecoration(
          borderRadius: radius,
          border: Border.all(color: albumPillBorder),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ?_lead(),
            _CompactBody(story: story, ink: ink, innerWidth: width),
          ],
        ),
      ),
    );
  }

  Widget? _lead() {
    final line = QuoteCard.firstLine(story.body);
    final gateway = photos;
    final store = cache;
    if (story.photoPaths.isEmpty || gateway == null || store == null) {
      if (line.isEmpty) return null;
      return CompactQuote(line: line);
    }
    return _CompactStrip(
      story: story,
      photos: gateway,
      cache: store,
      distance: distance,
      line: line,
    );
  }
}

double _cardWidth(double column, {required bool singleSide}) {
  final width = math.max(0.0, column);
  if (singleSide || width <= threadCompactCardMax) return width;
  return threadCompactCardMax;
}

class _CompactStrip extends StatelessWidget {
  const _CompactStrip({
    required this.story,
    required this.photos,
    required this.cache,
    required this.distance,
    required this.line,
  });

  final Story story;
  final PhotosGateway Function() photos;
  final ThreadPhotoCache cache;
  final int distance;
  final String line;

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    final opacity = reduced ? 1.0 : _photoOpacity(distance);
    return ExcludeSemantics(
      child: AspectRatio(
        aspectRatio: 2,
        child: FadeTransition(
          opacity: AlwaysStoppedAnimation<double>(opacity),
          child: ThreadPhoto(
            photos: photos(),
            cache: cache,
            path: story.photoPaths.first,
            editVersion: threadPhotoVersion(story, 0),
            displayPx: _stripDecodePx,
            fallback: (_) => _StripFallback(line: line),
          ),
        ),
      ),
    );
  }
}

double _photoOpacity(int distance) {
  return switch (distance) {
    0 => 1,
    1 => 0.6,
    _ => 0.3,
  };
}

class _StripFallback extends StatelessWidget {
  const _StripFallback({required this.line});

  final String line;

  @override
  Widget build(BuildContext context) {
    if (line.isEmpty) return const ColoredBox(color: albumParchment);
    return ColoredBox(
      color: albumParchment,
      child: CompactQuote(line: line),
    );
  }
}

class _CompactBody extends StatelessWidget {
  const _CompactBody({
    required this.story,
    required this.ink,
    required this.innerWidth,
  });

  final Story story;
  final Color ink;
  final double innerWidth;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(threadBodyPad),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _CompactDate(label: storyDateLabelFor(story)),
          const SizedBox(height: threadDateGap),
          _CompactTitle(title: story.title?.trim() ?? '', ink: ink),
          const SizedBox(height: threadBeforeDivider),
          CardChips(
            people: [for (final person in story.people) person.name],
            place: story.placeLabel,
            maxWidth: math.max(0, innerWidth - threadBodyPad * 2),
            maxRows: 1,
          ),
          const SizedBox(height: threadBeforeDivider),
          const ColoredBox(
            color: albumPillBorder,
            child: SizedBox(height: threadDivider),
          ),
          _CompactCount(count: story.photoPaths.length),
        ],
      ),
    );
  }
}

class _CompactDate extends StatelessWidget {
  const _CompactDate({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Text(
      label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: GoogleFonts.sourceSans3(
        fontSize: threadDateSize,
        color: albumInkDim,
      ),
    );
  }
}

class _CompactTitle extends StatelessWidget {
  const _CompactTitle({required this.title, required this.ink});

  final String title;
  final Color ink;

  @override
  Widget build(BuildContext context) {
    if (title.isEmpty) return const SizedBox.shrink();
    return Text(
      title,
      maxLines: threadCompactTitleLines,
      overflow: TextOverflow.ellipsis,
      style: GoogleFonts.newsreader(
        fontSize: threadCompactTitle,
        fontWeight: FontWeight.w400,
        color: ink,
      ),
    );
  }
}

class _CompactCount extends StatelessWidget {
  const _CompactCount({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    if (count <= 0) return const SizedBox.shrink();
    return ExcludeSemantics(
      child: Text(
        FamilyThreadCopy.photoCount(count),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: GoogleFonts.sourceSans3(
          fontSize: threadChipLabel,
          color: albumInkDim,
        ),
      ),
    );
  }
}

/// Reports height at the card width. A plain [SizedBox] measures the text at
/// the row width, then wraps it narrower and overflows the row.
class _CompactSlot extends SingleChildRenderObjectWidget {
  const _CompactSlot({required this.width, required super.child});

  final double width;

  @override
  RenderObject createRenderObject(BuildContext context) {
    return _RenderCompactSlot(width);
  }

  @override
  void updateRenderObject(BuildContext context, _RenderCompactSlot render) {
    render.width = width;
  }
}

class _RenderCompactSlot extends RenderProxyBox {
  _RenderCompactSlot(this._width);

  double _width;

  set width(double value) {
    if (_width == value) return;
    _width = value;
    markNeedsLayout();
  }

  @override
  double computeMinIntrinsicHeight(double width) => _heightAt(width);

  @override
  double computeMaxIntrinsicHeight(double width) => _heightAt(width);

  double _heightAt(double width) {
    final box = child;
    if (box == null) return 0;
    return box.getMaxIntrinsicHeight(math.min(width, _width));
  }

  @override
  void performLayout() {
    final box = child;
    final laid = math.min(_width, constraints.maxWidth);
    if (box == null) {
      size = constraints.constrain(Size(laid, 0));
      return;
    }
    box.layout(BoxConstraints.tightFor(width: laid), parentUsesSize: true);
    size = constraints.constrain(Size(box.size.width, box.size.height));
  }
}
