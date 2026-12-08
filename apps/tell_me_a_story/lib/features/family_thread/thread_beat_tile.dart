import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/theme/album_theme.dart';
import '../../data/photos_api.dart';
import '../../data/stories_api.dart';
import 'compact_card.dart';
import 'decade_mosaic.dart';
import 'family_thread_copy.dart';
import 'hollow_dot.dart';
import 'stitch_ring.dart';
import 'story_card.dart';
import 'thread_beat.dart';
import 'thread_filter.dart';
import 'thread_focus.dart';
import 'thread_photo_cache.dart';
import 'thread_row_metrics.dart';
import 'year_medallion.dart';

class ThreadBeatTile extends StatelessWidget {
  const ThreadBeatTile({
    super.key,
    required this.beat,
    required this.focusStoryId,
    required this.columnWidth,
    this.phone = false,
    this.areaWidth = 0,
    this.areaHeight = 0,
    this.bandOnLeft = true,
    this.distance = 0,
    this.ringToken = 0,
    this.onBeat,
    this.onCard,
    this.onOpen,
    this.onMore,
    this.filter = ThreadFilter.cleared,
    this.photos,
    this.cache,
  });

  final ThreadBeat beat;
  final String? focusStoryId;

  /// Side column width passed to the focused card.
  final double columnWidth;

  /// Phone column: the card fills from 72 to 16 short of the right edge.
  final bool phone;

  /// Thread area. Zero skips centring and the height cap.
  final double areaWidth;
  final double areaHeight;

  /// Medallion sits on the band side of an unfocused Browse row.
  final bool bandOnLeft;
  final int distance;
  final int ringToken;
  final void Function({required bool focused})? onBeat;
  final VoidCallback? onCard;
  final VoidCallback? onOpen;
  final VoidCallback? onMore;
  final ThreadFilter filter;
  final PhotosGateway Function()? photos;
  final ThreadPhotoCache? cache;

  @override
  Widget build(BuildContext context) {
    if (!filter.matchesBeat(beat)) {
      return _HollowBeat(
        beat: beat,
        focusStoryId: focusStoryId,
        filter: filter,
        bandOnLeft: bandOnLeft,
      );
    }
    final ink = distance >= 2 ? albumInkDim : albumInk;
    final ringOut = _browseFocus || _readFocus ? -threadStitchRingOutset : 0.0;
    final child = Stack(
      fit: StackFit.loose,
      clipBehavior: Clip.none,
      children: [
        _main(ink),
        if (distance == 0)
          Positioned(
            left: ringOut,
            top: ringOut,
            right: ringOut,
            bottom: ringOut,
            child: StitchRing(key: ValueKey<int>(ringToken)),
          ),
      ],
    );
    if (_browseFocus) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: threadBrowseFocusPad / 2),
        child: child,
      );
    }
    if (!_readFocus) return child;
    return Padding(
      padding: EdgeInsets.only(
        top: _expandedTop(context),
        bottom: threadExpandedLead,
      ),
      child: child,
    );
  }

  bool get _readFocus => distance == 0 && beat is StoryBeat;

  bool get _singleSide {
    return phone || (areaWidth > 0 && areaWidth < threadAlternatingMin);
  }

  double _expandedTop(BuildContext context) {
    final beat = this.beat;
    if (beat is! StoryBeat) return threadExpandedLead;
    final width = ExpandedCard.widthFor(
      column: columnWidth,
      areaWidth: areaWidth,
      singleSide: _singleSide,
    );
    final height = ExpandedCard.measure(
      story: beat.story,
      width: width,
      singleSide: _singleSide,
      areaHeight: areaHeight,
      scaler: MediaQuery.textScalerOf(context),
      direction: Directionality.of(context),
      hasGateway: photos != null && cache != null,
      hasOpen: onOpen != null,
    ).cardHeight;
    return ExpandedCard.topPad(height, areaHeight);
  }

  bool get _browseFocus {
    if (distance != 0) return false;
    return switch (beat) {
      YearBeat() => true,
      DecadeBeat() || StoryBeat() => false,
    };
  }

  Widget _main(Color ink) {
    final card = _focusedCard(ink);
    if (card != null) return card;
    return threadTap(
      _plain(ink),
      onBeat == null ? null : () => onBeat!(focused: distance == 0),
    );
  }

  Widget? _focusedCard(Color ink) {
    final beat = this.beat;
    return switch (beat) {
      final YearBeat year when distance == 0 => _yearCard(year, ink),
      StoryBeat(:final story) when distance == 0 => StoryCard(
        story: story,
        columnWidth: columnWidth,
        phone: phone,
        areaWidth: areaWidth,
        areaHeight: areaHeight,
        ink: ink,
        semanticsLabel: _label(),
        showBody: true,
        onCard: onCard,
        onOpen: onOpen,
        photos: photos,
        cache: cache,
      ),
      DecadeBeat() || YearBeat() || StoryBeat() => null,
    };
  }

  Widget _plain(Color ink) {
    final beat = this.beat;
    return switch (beat) {
      final DecadeBeat decade => _DecadeContents(
        beat: decade,
        ink: ink,
        filter: filter,
        leading: _mosaic(decade),
      ),
      final YearBeat year => _YearContents(
        beat: year,
        focusStoryId: focusStoryId,
        ink: ink,
        leading: _medallion(year),
        bandOnLeft: bandOnLeft,
        columnWidth: columnWidth,
      ),
      final StoryBeat story => _ReadContents(
        beat: story,
        ink: ink,
        columnWidth: columnWidth,
        singleSide: phone,
        distance: distance,
        photos: photos,
        cache: cache,
      ),
    };
  }

  Widget _yearCard(YearBeat year, Color ink) {
    final card = ThreadFocus.browseCardStory(year, focusId: focusStoryId);
    return StoryCard(
      story: card,
      columnWidth: columnWidth,
      phone: phone,
      ink: ink,
      semanticsLabel: _storyLabel(year.year, card),
      moreLabel: onMore == null ? null : _yearMore(year, card),
      onYear: onBeat == null ? null : () => onBeat!(focused: true),
      onCard: onCard,
      onMore: onMore,
      onOpen: onOpen,
      photos: photos,
      cache: cache,
    );
  }

  Widget _medallion(YearBeat beat) {
    return _ImageFade(
      distance: distance,
      child: YearMedallion(
        beat: beat,
        filter: filter,
        photos: photos,
        cache: cache,
      ),
    );
  }

  Widget _mosaic(DecadeBeat beat) {
    // A 112 mosaic has to sit in a 104 overview row.
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: _ImageFade(
        distance: distance,
        child: DecadeMosaic(
          stories: beat.stories,
          filter: filter,
          photos: photos,
          cache: cache,
        ),
      ),
    );
  }

  String _label() {
    final beat = this.beat;
    return switch (beat) {
      DecadeBeat() => FamilyThreadCopy.decadeBeat(
        beat.decadeStart,
        beat.stories.length,
      ),
      YearBeat() => _storyLabel(
        beat.year,
        ThreadFocus.browseCardStory(beat, focusId: focusStoryId),
      ),
      StoryBeat(:final story) => _storyLabel(story.publishedStart.year, story),
    };
  }
}

String _storyLabel(int year, Story story) {
  return _beatLabel(year, story.title?.trim() ?? '', story);
}

String? _yearMore(YearBeat beat, Story card) {
  final index = beat.stories.indexWhere((story) => story.id == card.id);
  final extra = beat.stories.length - index - 1;
  if (extra <= 0) return null;
  return FamilyThreadCopy.moreInYear(extra, beat.year);
}

class _HollowBeat extends StatelessWidget {
  const _HollowBeat({
    required this.beat,
    required this.focusStoryId,
    required this.filter,
    required this.bandOnLeft,
  });

  final ThreadBeat beat;
  final String? focusStoryId;
  final ThreadFilter filter;
  final bool bandOnLeft;

  @override
  Widget build(BuildContext context) {
    final story = ThreadFocus.representative(
      beat,
      previousFocusId: focusStoryId,
      filter: filter,
    );
    final title = story.title?.trim() ?? '';
    final child = switch (beat) {
      YearBeat() => _NonMatchYear(title: title, bandOnLeft: bandOnLeft),
      DecadeBeat() || StoryBeat() => const Center(child: HollowDot()),
    };
    return Semantics(
      label: FamilyThreadCopy.nonMatch(
        story.title ?? '',
        story.publishedStart.year,
      ),
      excludeSemantics: true,
      child: child,
    );
  }
}

class _NonMatchYear extends StatelessWidget {
  const _NonMatchYear({required this.title, required this.bandOnLeft});

  final String title;
  final bool bandOnLeft;

  @override
  Widget build(BuildContext context) {
    final text = Expanded(child: _label());
    const gap = SizedBox(width: threadMedallionGap);
    const dot = HollowDot();
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: threadNonMatchingExtent),
      child: Row(children: bandOnLeft ? [dot, gap, text] : [text, gap, dot]),
    );
  }

  Widget _label() {
    return Text(
      title,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      textAlign: bandOnLeft ? TextAlign.start : TextAlign.end,
      style: _browseMetaStyle(),
    );
  }
}

class _DecadeContents extends StatelessWidget {
  const _DecadeContents({
    required this.beat,
    required this.ink,
    required this.filter,
    required this.leading,
  });

  final DecadeBeat beat;
  final Color ink;
  final ThreadFilter filter;
  final Widget leading;

  @override
  Widget build(BuildContext context) {
    final total = beat.stories.length;
    final active = filter.isActive;
    final matched = active ? filter.countStories(beat.stories).n : total;
    final text = active
        ? FamilyThreadCopy.decadeFiltered(beat.decadeStart, matched, total)
        : FamilyThreadCopy.decadeLabel(beat.decadeStart, total);
    return Semantics(
      label: active
          ? text
          : FamilyThreadCopy.decadeBeat(beat.decadeStart, total),
      excludeSemantics: true,
      child: Row(
        children: [
          leading,
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(color: ink),
            ),
          ),
        ],
      ),
    );
  }
}

class _YearContents extends StatelessWidget {
  const _YearContents({
    required this.beat,
    required this.focusStoryId,
    required this.ink,
    required this.leading,
    required this.bandOnLeft,
    required this.columnWidth,
  });

  final YearBeat beat;
  final String? focusStoryId;
  final Color ink;
  final Widget leading;
  final bool bandOnLeft;
  final double columnWidth;

  @override
  Widget build(BuildContext context) {
    final story = ThreadFocus.browseCardStory(beat, focusId: focusStoryId);
    final title = story.title?.trim() ?? '';
    return Semantics(
      label: _beatLabel(beat.year, title, story),
      excludeSemantics: true,
      child: _row(context, story, title),
    );
  }

  Widget _row(BuildContext context, Story story, String title) {
    final copy = Expanded(child: _copy(context, story, title));
    const gap = SizedBox(width: threadMedallionGap);
    final minHeight = _browseMinHeight(
      title,
      columnWidth,
      _browseTitleStyle(ink),
      MediaQuery.textScalerOf(context),
      direction: Directionality.of(context),
    );
    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: minHeight),
      child: Row(
        children: bandOnLeft ? [leading, gap, copy] : [copy, gap, leading],
      ),
    );
  }

  Widget _copy(BuildContext context, Story story, String title) {
    final meta = _yearMeta(story);
    final align = bandOnLeft ? TextAlign.start : TextAlign.end;
    return Column(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: bandOnLeft
          ? CrossAxisAlignment.start
          : CrossAxisAlignment.end,
      children: [
        Text(
          '${beat.year}',
          style: Theme.of(context).textTheme.labelLarge?.copyWith(color: ink),
        ),
        if (title.isNotEmpty) _title(title, align),
        if (meta != null) _meta(meta, align),
      ],
    );
  }

  Widget _title(String title, TextAlign align) {
    return Text(
      title,
      maxLines: threadPlainTitleLines,
      overflow: TextOverflow.ellipsis,
      textAlign: align,
      style: _browseTitleStyle(ink),
    );
  }

  Widget _meta(String meta, TextAlign align) {
    return Text(
      meta,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      textAlign: align,
      style: _browseMetaStyle(),
    );
  }
}

TextStyle _browseTitleStyle(Color ink) {
  return GoogleFonts.newsreader(
    fontSize: threadPlainTitle,
    fontWeight: FontWeight.w400,
    color: ink,
  );
}

TextStyle _browseMetaStyle() {
  return GoogleFonts.sourceSans3(fontSize: threadDateSize, color: albumInkDim);
}

double _browseMinHeight(
  String title,
  double width,
  TextStyle style,
  TextScaler scaler, {
  required TextDirection direction,
}) {
  final textWidth = width - threadMedallion - threadMedallionGap;
  if (title.isEmpty || !textWidth.isFinite || textWidth <= 0) {
    return threadBrowseOneLineExtent;
  }
  final painter = TextPainter(
    text: TextSpan(text: title, style: style),
    textDirection: direction,
    textScaler: scaler,
    maxLines: threadPlainTitleLines,
  )..layout(maxWidth: textWidth);
  final lines = painter.computeLineMetrics().length;
  painter.dispose();
  return lines > 1 ? threadBrowseTwoLineExtent : threadBrowseOneLineExtent;
}

String? _yearMeta(Story story) {
  final place = story.placeLabel?.trim() ?? '';
  final names = [
    for (final person in story.people)
      if (person.name.trim().isNotEmpty) person.name.trim(),
  ].join(', ');
  if (place.isEmpty) return names.isEmpty ? null : names;
  if (names.isEmpty) return place;
  return '$place · $names';
}

class _ReadContents extends StatelessWidget {
  const _ReadContents({
    required this.beat,
    required this.ink,
    required this.columnWidth,
    required this.singleSide,
    required this.distance,
    this.photos,
    this.cache,
  });

  final StoryBeat beat;
  final Color ink;
  final double columnWidth;
  final bool singleSide;
  final int distance;
  final PhotosGateway Function()? photos;
  final ThreadPhotoCache? cache;

  @override
  Widget build(BuildContext context) {
    final story = beat.story;
    final title = story.title?.trim() ?? '';
    return Semantics(
      label: _beatLabel(story.publishedStart.year, title, story),
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: threadCompactRowPad / 2),
        child: CompactCard(
          story: story,
          ink: ink,
          columnWidth: columnWidth,
          singleSide: singleSide,
          distance: distance,
          photos: photos,
          cache: cache,
        ),
      ),
    );
  }
}

String _beatLabel(int year, String title, Story story) {
  final parts = <String>['$year'];
  if (title.isNotEmpty) parts.add(title);
  final place = story.placeLabel?.trim();
  if (place != null && place.isNotEmpty) parts.add(place);
  final names = <String>[
    for (final person in story.people)
      if (person.name.trim().isNotEmpty) person.name.trim(),
  ];
  if (names.isNotEmpty) parts.add(names.join(', '));
  final photos = story.photoPaths.length;
  if (photos > 0) parts.add(FamilyThreadCopy.photoCount(photos));
  return parts.join(', ');
}

class _ImageFade extends StatelessWidget {
  const _ImageFade({required this.distance, required this.child});

  final int distance;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    // P3b forbids Opacity. The thread test rejects that widget.
    return FadeTransition(
      opacity: AlwaysStoppedAnimation<double>(
        reduced ? 1 : _imageOpacity(distance),
      ),
      child: child,
    );
  }
}

double _imageOpacity(int distance) {
  return switch (distance) {
    0 => 1,
    1 => threadImageOpacityNear,
    _ => threadImageOpacityFar,
  };
}
