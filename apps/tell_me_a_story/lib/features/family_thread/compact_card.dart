import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/theme/album_theme.dart';
import '../../data/photos_api.dart';
import '../../data/stories_api.dart';
import '../stories/story_date.dart';
import 'card_chips.dart';
import 'card_slot.dart';
import 'card_styles.dart';
import 'compact_quote.dart';
import 'family_thread_copy.dart';
import 'quote_card.dart';
import 'thread_photo.dart';
import 'thread_photo_cache.dart';
import 'thread_row_metrics.dart';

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
    final width = cardWidth(
      columnWidth,
      max: threadCompactCardMax,
      singleSide: singleSide,
    );
    final radius = BorderRadius.circular(albumCardRadius);
    return CardSlot(
      width: width,
      child: Container(
        key: const Key('thread-compact-card'),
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
            _CompactBody(story: story, ink: ink, width: width),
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
        child: LayoutBuilder(
          builder: (context, constraints) {
            return FadeTransition(
              opacity: AlwaysStoppedAnimation<double>(opacity),
              child: ThreadPhoto(
                photos: photos(),
                cache: cache,
                path: story.photoPaths.first,
                editVersion: threadPhotoVersion(story, 0),
                displayPx: constraints.maxWidth.round(),
                fallback: (_) => ColoredBox(
                  color: albumParchment,
                  child: line.isEmpty ? null : CompactQuote(line: line),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

double _photoOpacity(int distance) {
  return switch (distance) {
    0 => 1,
    1 => threadImageOpacityNear,
    _ => threadImageOpacityFar,
  };
}

class _CompactBody extends StatelessWidget {
  const _CompactBody({
    required this.story,
    required this.ink,
    required this.width,
  });

  final Story story;
  final Color ink;
  final double width;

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
            maxWidth: math.max(0, width - threadBodyPad * 2),
            maxRows: 1,
          ),
          const SizedBox(height: threadBeforeDivider),
          cardDivider,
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
        style: cardPhotoCountStyle(),
      ),
    );
  }
}
