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
import 'thread_keyboard.dart';
import 'thread_row_metrics.dart';
import 'year_medallion.dart';

class ThreadBeatTile extends StatelessWidget {
  const ThreadBeatTile({
    super.key,
    required this.beat,
    required this.focusStoryId,
    required this.columnWidth,
    this.phone = false,
    this.areaHeight = 0,
    this.bandOnLeft = true,
    this.distance = 0,
    this.highlightDistance,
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

  final double areaHeight;

  /// Medallion sits on the band side of an unfocused Browse row.
  final bool bandOnLeft;
  final int distance;
  final int? highlightDistance;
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
      return _overviewPad(
        _HollowBeat(
          beat: beat,
          focusStoryId: focusStoryId,
          filter: filter,
          bandOnLeft: bandOnLeft,
        ),
      );
    }
    final paint = highlightDistance ?? distance;
    final ink = paint >= 2 ? albumInkDim : albumInk;
    final uniformRing = _browseFocus || beat is StoryBeat;
    final browseHighlightRing = !uniformRing && beat is YearBeat && paint == 0;
    final ringLeft = uniformRing
        ? -threadStitchRingOutset
        : browseHighlightRing
        ? -threadBrowseRingOutsetX
        : 0.0;
    final ringRight = ringLeft;
    final ringTop = uniformRing ? -threadStitchRingOutset : 0.0;
    final ringBottom = uniformRing ? -threadStitchRingOutset : 0.0;
    final overviewFocus = paint == 0 && beat is DecadeBeat;
    final child = Stack(
      fit: StackFit.loose,
      clipBehavior: Clip.none,
      children: [
        _main(ink),
        if (paint == 0 && !overviewFocus)
          Positioned(
            left: ringLeft,
            top: ringTop,
            right: ringRight,
            bottom: ringBottom,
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
    if (beat is StoryBeat && !_readFocus) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: threadCompactRowPad / 2),
        child: child,
      );
    }
    if (!_readFocus) return _overviewPad(child);
    final topLead = phone ? threadExpandedLead : threadExpandedChipRoom;
    return Padding(
      padding: EdgeInsets.only(top: topLead, bottom: threadExpandedLead),
      child: child,
    );
  }

  Widget _overviewPad(Widget child) {
    if (beat is! DecadeBeat) return child;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: threadOverviewRowPad / 2),
      child: child,
    );
  }

  bool get _readFocus => distance == 0 && beat is StoryBeat;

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
    if (beat is DecadeBeat) return _plain(ink);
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
        bandOnLeft: bandOnLeft,
        distance: distance,
        singleSide: phone,
        onBeat: onBeat,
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
        distance: highlightDistance ?? distance,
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
      distance: highlightDistance ?? distance,
      child: YearMedallion(
        beat: beat,
        filter: filter,
        photos: photos,
        cache: cache,
      ),
    );
  }

  Widget _mosaic(DecadeBeat beat) {
    final diameter = _mosaicDiameter();
    final mosaic = _ImageFade(
      distance: highlightDistance ?? distance,
      child: DecadeMosaic(
        stories: beat.stories,
        filter: filter,
        diameter: diameter,
        photos: photos,
        cache: cache,
      ),
    );
    if ((highlightDistance ?? distance) != 0) return mosaic;
    return SizedBox(
      width: diameter,
      height: diameter,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          mosaic,
          Positioned(
            left: -threadStitchRingOutset,
            top: -threadStitchRingOutset,
            right: -threadStitchRingOutset,
            bottom: -threadStitchRingOutset,
            child: StitchRing(key: ValueKey<int>(ringToken), circle: true),
          ),
        ],
      ),
    );
  }

  double _mosaicDiameter() {
    final focused = distance == 0;
    if (phone) {
      return focused ? threadMosaicFocusedSingle : threadMosaicUnfocusedSingle;
    }
    return focused ? threadMosaicFocused : threadMosaicUnfocused;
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
    final label = switch (beat) {
      DecadeBeat(:final decadeStart) => '${decadeStart}s',
      YearBeat() || StoryBeat() => title,
    };
    final child = _NonMatchRow(label: label, bandOnLeft: bandOnLeft);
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

class _NonMatchRow extends StatelessWidget {
  const _NonMatchRow({required this.label, required this.bandOnLeft});

  final String label;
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
      label,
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
    required this.bandOnLeft,
    required this.distance,
    required this.singleSide,
    this.onBeat,
  });

  final DecadeBeat beat;
  final Color ink;
  final ThreadFilter filter;
  final Widget leading;
  final bool bandOnLeft;
  final int distance;
  final bool singleSide;
  final void Function({required bool focused})? onBeat;

  @override
  Widget build(BuildContext context) {
    final total = beat.stories.length;
    final active = filter.isActive;
    final matched = active ? filter.countStories(beat.stories).n : total;
    final tap = onBeat == null ? null : () => onBeat!(focused: distance == 0);
    return _row(matched, total, active, tap);
  }

  Widget _row(int matched, int total, bool active, VoidCallback? tap) {
    const gap = SizedBox(width: threadMosaicLabelGap);
    final mosaic = threadTap(ExcludeSemantics(child: leading), tap);
    final labels = Expanded(child: _labels(matched, total, active, tap));
    return Row(
      children: bandOnLeft ? [mosaic, gap, labels] : [labels, gap, mosaic],
    );
  }

  Widget _labels(int matched, int total, bool active, VoidCallback? tap) {
    final align = bandOnLeft ? TextAlign.start : TextAlign.end;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: bandOnLeft
          ? CrossAxisAlignment.start
          : CrossAxisAlignment.end,
      children: [
        Semantics(
          label: active
              ? FamilyThreadCopy.decadeFiltered(
                  beat.decadeStart,
                  matched,
                  total,
                )
              : FamilyThreadCopy.decadeBeat(beat.decadeStart, total),
          excludeSemantics: true,
          child: _copy(
            matched: matched,
            total: total,
            active: active,
            tap: tap,
            align: align,
          ),
        ),
        if (distance == 0 && onBeat != null)
          _BrowseDecadeLink(
            decade: beat.decadeStart,
            bandOnLeft: bandOnLeft,
            singleSide: singleSide,
            onPressed: () => onBeat!(focused: true),
          ),
      ],
    );
  }

  Widget _copy({
    required int matched,
    required int total,
    required bool active,
    required VoidCallback? tap,
    required TextAlign align,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: bandOnLeft
          ? CrossAxisAlignment.start
          : CrossAxisAlignment.end,
      children: [
        threadTap(
          Text('${beat.decadeStart}s', textAlign: align, style: _decadeStyle()),
          tap,
        ),
        threadTap(
          Text(
            active
                ? FamilyThreadCopy.decadeFilterCount(matched, total)
                : FamilyThreadCopy.stories(total),
            textAlign: align,
            style: GoogleFonts.sourceSans3(fontSize: 13, color: albumInkDim),
          ),
          tap,
        ),
      ],
    );
  }

  TextStyle _decadeStyle() {
    final focused = distance == 0;
    final size = singleSide ? (focused ? 32.0 : 28.0) : (focused ? 36.0 : 32.0);
    return GoogleFonts.newsreader(
      fontSize: size,
      fontWeight: focused ? FontWeight.w700 : FontWeight.w400,
      color: ink,
    );
  }
}

class _BrowseDecadeLink extends StatefulWidget {
  const _BrowseDecadeLink({
    required this.decade,
    required this.bandOnLeft,
    required this.singleSide,
    required this.onPressed,
  });

  final int decade;
  final bool bandOnLeft;
  final bool singleSide;
  final VoidCallback onPressed;

  @override
  State<_BrowseDecadeLink> createState() => _BrowseDecadeLinkState();
}

class _BrowseDecadeLinkState extends State<_BrowseDecadeLink> {
  final _node = FocusNode();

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
    final ring = _node.hasFocus;
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onKeyEvent: threadKeepArrowKeys,
      child: Container(
        key: const Key('browse-decade-ring'),
        padding: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(albumCardRadius),
          border: Border.all(
            color: ring ? albumTerracotta : albumBackdropClear,
            width: 2,
          ),
        ),
        child: TextButton(
          key: const Key('browse-decade'),
          focusNode: _node,
          onPressed: widget.onPressed,
          style: TextButton.styleFrom(
            foregroundColor: albumTerracotta,
            minimumSize: const Size(44, 44),
            visualDensity: VisualDensity.standard,
            tapTargetSize: MaterialTapTargetSize.padded,
            padding: widget.singleSide || widget.bandOnLeft
                ? EdgeInsets.zero
                : const EdgeInsets.symmetric(horizontal: 8),
            textStyle: GoogleFonts.sourceSans3(
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
          child: SizedBox(
            width: double.infinity,
            child: _BrowseDecadeLabel(
              decade: widget.decade,
              alignEnd: !widget.bandOnLeft,
            ),
          ),
        ),
      ),
    );
  }
}

class _BrowseDecadeLabel extends StatelessWidget {
  const _BrowseDecadeLabel({required this.decade, required this.alignEnd});

  final int decade;
  final bool alignEnd;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: alignEnd
          ? MainAxisAlignment.end
          : MainAxisAlignment.start,
      children: [
        Flexible(
          child: Text(
            FamilyThreadCopy.browseDecade(decade),
            textAlign: alignEnd ? TextAlign.end : TextAlign.start,
          ),
        ),
        const SizedBox(width: 4),
        const ExcludeSemantics(child: Icon(Icons.arrow_forward, size: 16)),
      ],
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
    final copy = Expanded(child: _copy(story, title));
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

  Widget _copy(Story story, String title) {
    final meta = _yearMeta(story);
    final align = bandOnLeft ? TextAlign.start : TextAlign.end;
    return Column(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: bandOnLeft
          ? CrossAxisAlignment.start
          : CrossAxisAlignment.end,
      children: [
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
      child: CompactCard(
        story: story,
        ink: ink,
        columnWidth: columnWidth,
        singleSide: singleSide,
        distance: distance,
        photos: photos,
        cache: cache,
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
