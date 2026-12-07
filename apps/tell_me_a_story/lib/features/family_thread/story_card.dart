import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/theme/album_theme.dart';
import '../../data/photos_api.dart';
import '../../data/stories_api.dart';
import '../stories/story_date.dart';
import 'card_chips.dart';
import 'family_thread_copy.dart';
import 'photo_cover.dart';
import 'photo_fan.dart';
import 'quote_card.dart';
import 'thread_photo_cache.dart';
import 'thread_row_metrics.dart';

class StoryCard extends StatefulWidget {
  const StoryCard({
    super.key,
    required this.story,
    required this.ink,
    required this.columnWidth,
    required this.semanticsLabel,
    this.phone = false,
    this.bandOnLeft = true,
    this.moreLabel,
    this.showBody = false,
    this.onYear,
    this.onCard,
    this.onMore,
    this.onOpen,
    this.photos,
    this.cache,
  });

  final Story story;
  final Color ink;

  /// Width of the side column the card is laid out in.
  final double columnWidth;

  /// Phone lays the title across the column instead of beside the art.
  final bool phone;

  /// Browse card sits against the band. Read ignores this.
  final bool bandOnLeft;
  final String semanticsLabel;
  final String? moreLabel;
  final bool showBody;
  final VoidCallback? onYear;
  final VoidCallback? onCard;
  final VoidCallback? onMore;
  final VoidCallback? onOpen;
  final PhotosGateway Function()? photos;
  final ThreadPhotoCache? cache;

  @override
  State<StoryCard> createState() => _StoryCardState();
}

enum _CardArt { none, cover, fan }

/// Browse row height when the card is not given a finite height.
const _fallbackRowHeight = 64.0;

/// Gap between the card and the side of its column.
const _cardEdgePad = 4.0;

/// Width kept for the date and title when Open story is absent.
const _copyReserve = 96.0;

/// Width kept for the date line and the Open story button.
const _openReserve = 200.0;

/// Narrowest slot that still keeps a 4:3 cover readable.
const _minSlotWidth = 48.0;

class _StoryCardState extends State<StoryCard> {
  var _coverQuote = false;

  Story get story => widget.story;
  Color get ink => widget.ink;
  double get columnWidth => widget.columnWidth;
  bool get phone => widget.phone;
  String get semanticsLabel => widget.semanticsLabel;
  String? get moreLabel => widget.moreLabel;
  bool get showBody => widget.showBody;
  VoidCallback? get onYear => widget.onYear;
  VoidCallback? get onCard => widget.onCard;
  VoidCallback? get onMore => widget.onMore;
  VoidCallback? get onOpen => widget.onOpen;
  PhotosGateway Function()? get photos => widget.photos;
  ThreadPhotoCache? get cache => widget.cache;

  void _setCoverQuote(bool showing) {
    if (!mounted || _coverQuote == showing) return;
    setState(() => _coverQuote = showing);
  }

  @override
  Widget build(BuildContext context) {
    if (!showBody) {
      return _BrowseStoryCard(
        story: story,
        columnWidth: columnWidth,
        phone: phone,
        bandOnLeft: widget.bandOnLeft,
        semanticsLabel: semanticsLabel,
        moreLabel: moreLabel,
        onYear: onYear ?? onCard,
        onCard: onCard,
        onMore: onMore,
        onOpen: onOpen,
        photos: photos,
        cache: cache,
      );
    }
    if (phone) return _phoneCard(context, math.max(0.0, columnWidth));
    final width = math.max(0.0, columnWidth - _cardEdgePad);
    return Padding(
      padding: const EdgeInsets.only(right: _cardEdgePad),
      child: _row(context, BoxConstraints(maxWidth: width)),
    );
  }

  Widget _phoneCard(BuildContext context, double width) {
    return SizedBox(
      width: width,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(height: width * 3 / 4, child: _art()),
          _copy(context),
          if (onOpen != null)
            Align(
              alignment: Alignment.centerRight,
              child: _OpenStoryButton(onPressed: onOpen!),
            ),
        ],
      ),
    );
  }

  Widget _row(BuildContext context, BoxConstraints constraints) {
    final slot = _slot(constraints);
    return Row(
      children: [
        SizedBox(width: slot.width, height: slot.height, child: _art()),
        Expanded(child: _copy(context)),
        if (onOpen != null) _OpenStoryButton(onPressed: onOpen!),
      ],
    );
  }

  Size _slot(BoxConstraints constraints) {
    final full = constraints.maxHeight.isFinite
        ? constraints.maxHeight
        : _fallbackRowHeight;
    final wanted = full * 4 / 3;
    if (!constraints.maxWidth.isFinite) return Size(wanted, full);
    final reserve = onOpen == null ? _copyReserve : _openReserve;
    final cap = constraints.maxWidth - reserve;
    if (cap >= wanted) return Size(wanted, full);
    final width = cap < _minSlotWidth ? _minSlotWidth : cap;
    return Size(width, width * 3 / 4);
  }

  _CardArt get _artKind {
    if (story.photoPaths.isEmpty || photos == null || cache == null) {
      return _CardArt.none;
    }
    if (story.photoPaths.length == 1) return _CardArt.cover;
    return _CardArt.fan;
  }

  Widget _art() {
    final line = QuoteCard.firstLine(story.body);
    final gateway = photos;
    final store = cache;
    if (gateway == null || store == null) {
      return _fitted(QuoteCard(line: line));
    }
    return switch (_artKind) {
      _CardArt.none => _fitted(QuoteCard(line: line)),
      _CardArt.cover => PhotoCover(
        story: story,
        photos: gateway,
        cache: store,
        line: line,
        onQuote: _setCoverQuote,
      ),
      _CardArt.fan => _fitted(
        PhotoFan(story: story, photos: gateway, cache: store),
      ),
    };
  }

  Widget _fitted(Widget child) {
    return FittedBox(
      fit: BoxFit.contain,
      alignment: Alignment.centerLeft,
      child: child,
    );
  }

  Widget _copy(BuildContext context) {
    return Semantics(
      label: semanticsLabel,
      excludeSemantics: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _dateLine(context),
          _title(context),
          if (showBody) _body(context),
          if (showBody) _places(context),
        ],
      ),
    );
  }

  Widget _dateLine(BuildContext context) {
    if (showBody || moreLabel == null) return _date(context);
    return Row(
      children: [
        Flexible(child: _date(context)),
        const SizedBox(width: 8),
        Flexible(child: _more(context)),
      ],
    );
  }

  Widget _date(BuildContext context) {
    final detail = _detail(story);
    final date = storyDateLabelFor(story);
    final line = !showBody && detail != null ? '$date · $detail' : date;
    return threadTap(
      Text(
        line,
        key: const Key('thread-year'),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: Theme.of(context).textTheme.labelLarge?.copyWith(color: ink),
      ),
      onYear ?? onCard,
    );
  }

  Widget _title(BuildContext context) {
    final title = story.title?.trim() ?? '';
    if (title.isEmpty) return const SizedBox.shrink();
    return threadTap(
      Text(
        title,
        maxLines: phone || showBody ? 3 : 1,
        overflow: TextOverflow.ellipsis,
        style: Theme.of(context).textTheme.titleMedium?.copyWith(color: ink),
      ),
      onCard,
    );
  }

  Widget _body(BuildContext context) {
    final text = _bodyText();
    if (text.isEmpty) return const SizedBox.shrink();
    return threadTap(
      Text(
        text,
        maxLines: 3,
        overflow: TextOverflow.ellipsis,
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: ink),
      ),
      onCard,
    );
  }

  String _bodyText() {
    final body = story.body?.trim() ?? '';
    if (body.isEmpty) return '';
    final quote = switch (_artKind) {
      _CardArt.none => true,
      _CardArt.fan => false,
      _CardArt.cover => _coverQuote,
    };
    if (!quote) return body;
    return QuoteCard.remainder(body);
  }

  Widget _places(BuildContext context) {
    final detail = _detail(story);
    if (detail == null) return const SizedBox.shrink();
    return threadTap(
      Text(
        detail,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: Theme.of(context).textTheme.labelLarge?.copyWith(color: ink),
      ),
      onCard,
    );
  }

  Widget _more(BuildContext context) {
    return threadTap(
      Text(
        moreLabel!,
        key: const Key('thread-more'),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: Theme.of(context).textTheme.labelLarge
            ?.copyWith(color: albumTerracotta),
      ),
      onMore,
    );
  }
}

Widget threadTap(Widget child, VoidCallback? onTap) {
  if (onTap == null) return child;
  return GestureDetector(
    onTap: onTap,
    behavior: HitTestBehavior.opaque,
    child: child,
  );
}

String? _detail(Story story) {
  final place = story.placeLabel?.trim();
  final names = [
    for (final person in story.people)
      if (person.name.trim().isNotEmpty) person.name.trim(),
  ];
  final parts = [
    if (place != null && place.isNotEmpty) place,
    if (names.isNotEmpty) names.join(', '),
  ];
  if (parts.isEmpty) return null;
  return parts.join(' · ');
}

class _OpenStoryButton extends StatefulWidget {
  const _OpenStoryButton({required this.onPressed, this.arrow = false});

  final VoidCallback onPressed;
  final bool arrow;

  @override
  State<_OpenStoryButton> createState() => _OpenStoryButtonState();
}

class _OpenStoryButtonState extends State<_OpenStoryButton> {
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
    final button = TextButton(
      key: const Key('open-story'),
      focusNode: _node,
      onPressed: widget.onPressed,
      style: TextButton.styleFrom(
        minimumSize: const Size(44, 44),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        padding: widget.arrow
            ? EdgeInsets.zero
            : const EdgeInsets.symmetric(horizontal: 8),
        foregroundColor: albumTerracotta,
      ),
      child: widget.arrow
          ? _ArrowLabel(focused: ring)
          : const Text(FamilyThreadCopy.openStory),
    );
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onKeyEvent: _keepArrows,
      child: widget.arrow ? button : _FocusRing(focused: ring, child: button),
    );
  }
}

class _FocusRing extends StatelessWidget {
  const _FocusRing({required this.focused, required this.child});

  final bool focused;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('open-story-ring'),
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(albumCardRadius),
        border: Border.all(
          color: focused ? albumTerracotta : albumBackdropClear,
          width: 2,
        ),
      ),
      child: child,
    );
  }
}

class _ArrowLabel extends StatelessWidget {
  const _ArrowLabel({required this.focused});

  final bool focused;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('open-story-ring'),
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(albumCardRadius),
        border: Border.all(
          color: focused ? albumTerracotta : albumBackdropClear,
          width: 2,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            FamilyThreadCopy.openStory,
            style: GoogleFonts.sourceSans3(
              fontSize: 14,
              height: 1,
              fontWeight: FontWeight.w600,
              color: albumTerracotta,
            ),
          ),
          const SizedBox(width: 4),
          const Icon(Icons.arrow_forward, size: 16, color: albumTerracotta),
        ],
      ),
    );
  }
}

KeyEventResult _keepArrows(FocusNode node, KeyEvent event) {
  if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
    return KeyEventResult.ignored;
  }
  return switch (event.logicalKey) {
    LogicalKeyboardKey.arrowUp ||
    LogicalKeyboardKey.arrowDown ||
    LogicalKeyboardKey.arrowLeft ||
    LogicalKeyboardKey.arrowRight => KeyEventResult.handled,
    _ => KeyEventResult.ignored,
  };
}

class _BrowseStoryCard extends StatelessWidget {
  const _BrowseStoryCard({
    required this.story,
    required this.columnWidth,
    required this.phone,
    required this.bandOnLeft,
    required this.semanticsLabel,
    required this.moreLabel,
    required this.onYear,
    required this.onCard,
    required this.onMore,
    required this.onOpen,
    required this.photos,
    required this.cache,
  });

  final Story story;
  final double columnWidth;
  final bool phone;
  final bool bandOnLeft;
  final String semanticsLabel;
  final String? moreLabel;
  final VoidCallback? onYear;
  final VoidCallback? onCard;
  final VoidCallback? onMore;
  final VoidCallback? onOpen;
  final PhotosGateway Function()? photos;
  final ThreadPhotoCache? cache;

  @override
  Widget build(BuildContext context) {
    final width = _browseWidth(columnWidth, phone: phone);
    return Align(
      alignment: bandOnLeft ? Alignment.centerLeft : Alignment.centerRight,
      heightFactor: 1,
      child: Container(
        key: const Key('browse-story-card'),
        width: width,
        clipBehavior: Clip.antiAlias,
        foregroundDecoration: BoxDecoration(
          borderRadius: BorderRadius.circular(albumCardRadius),
          border: const Border.fromBorderSide(
            BorderSide(color: albumTerracotta),
          ),
        ),
        decoration: BoxDecoration(
          color: albumPaleRose,
          borderRadius: BorderRadius.circular(albumCardRadius),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _BrowseCover(story: story, photos: photos, cache: cache),
            _BrowseBody(
              story: story,
              width: width,
              semanticsLabel: semanticsLabel,
              moreLabel: moreLabel,
              onYear: onYear,
              onCard: onCard,
              onMore: onMore,
              onOpen: onOpen,
            ),
          ],
        ),
      ),
    );
  }
}

double _browseWidth(double column, {required bool phone}) {
  final raw = math.max(0.0, column);
  if (phone) return raw;
  return raw.clamp(threadBrowseCardMin, threadBrowseCardMax).toDouble();
}

class _BrowseCover extends StatelessWidget {
  const _BrowseCover({
    required this.story,
    required this.photos,
    required this.cache,
  });

  final Story story;
  final PhotosGateway Function()? photos;
  final ThreadPhotoCache? cache;

  @override
  Widget build(BuildContext context) {
    final line = QuoteCard.firstLine(story.body);
    final gateway = photos;
    final store = cache;
    if (gateway == null || store == null || story.photoPaths.isEmpty) {
      return _BrowseQuote(line: line);
    }
    return PhotoCover(
      story: story,
      photos: gateway,
      cache: store,
      line: line,
      onQuote: _ignoreQuote,
    );
  }
}

void _ignoreQuote(bool showing) {}

class _BrowseQuote extends StatelessWidget {
  const _BrowseQuote({required this.line});

  final String line;

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 4 / 3,
      child: ColoredBox(
        color: albumParchment,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: QuoteCard(line: line),
        ),
      ),
    );
  }
}

class _BrowseBody extends StatelessWidget {
  const _BrowseBody({
    required this.story,
    required this.width,
    required this.semanticsLabel,
    required this.moreLabel,
    required this.onYear,
    required this.onCard,
    required this.onMore,
    required this.onOpen,
  });

  final Story story;
  final double width;
  final String semanticsLabel;
  final String? moreLabel;
  final VoidCallback? onYear;
  final VoidCallback? onCard;
  final VoidCallback? onMore;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final open = onOpen;
    return Semantics(
      label: semanticsLabel,
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.all(threadBodyPad),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _BrowseDate(story: story, onTap: onYear),
            const SizedBox(height: threadDateGap),
            _BrowseTitle(title: story.title?.trim() ?? '', onTap: onCard),
            const SizedBox(height: threadBeforeDivider),
            CardChips(
              people: [for (final person in story.people) person.name],
              place: story.placeLabel,
              maxWidth: width - threadBodyPad * 2,
            ),
            if (moreLabel != null)
              _BrowseMore(label: moreLabel!, onTap: onMore),
            const SizedBox(height: threadBeforeDivider),
            const SizedBox(
              height: threadDivider,
              child: ColoredBox(color: albumPillBorder),
            ),
            _BrowseFooter(count: story.photoPaths.length, onOpen: open),
          ],
        ),
      ),
    );
  }
}

class _BrowseDate extends StatelessWidget {
  const _BrowseDate({required this.story, required this.onTap});

  final Story story;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final height = MediaQuery.textScalerOf(context).scale(threadDateSize);
    return threadTap(
      SizedBox(
        height: height,
        child: Text(
          storyDateLabelFor(story),
          key: const Key('thread-year'),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          strutStyle: const StrutStyle(
            fontSize: threadDateSize,
            height: 1,
            forceStrutHeight: true,
            fontWeight: FontWeight.w700,
          ),
          style: GoogleFonts.sourceSans3(
            fontSize: threadDateSize,
            height: 1,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.5,
            color: albumInkDim,
          ),
        ),
      ),
      onTap,
    );
  }
}

class _BrowseTitle extends StatelessWidget {
  const _BrowseTitle({required this.title, required this.onTap});

  final String title;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    if (title.isEmpty) return const SizedBox.shrink();
    return threadTap(
      Text(
        title,
        maxLines: threadBrowseTitleLines,
        overflow: TextOverflow.ellipsis,
        strutStyle: const StrutStyle(
          fontSize: threadBrowseTitle,
          height: threadBrowseTitleHeight,
          forceStrutHeight: true,
          fontWeight: FontWeight.w400,
        ),
        style: GoogleFonts.newsreader(
          fontSize: threadBrowseTitle,
          height: threadBrowseTitleHeight,
          fontWeight: FontWeight.w400,
          color: albumInk,
        ),
      ),
      onTap,
    );
  }
}

class _BrowseMore extends StatelessWidget {
  const _BrowseMore({required this.label, required this.onTap});

  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: threadFooter,
      child: threadTap(
        Align(
          alignment: Alignment.centerLeft,
          child: Text(
            label,
            key: const Key('thread-more'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.sourceSans3(
              fontSize: threadChipLabel,
              height: 1,
              fontWeight: FontWeight.w600,
              color: albumTerracotta,
            ),
          ),
        ),
        onTap,
      ),
    );
  }
}

class _BrowseFooter extends StatelessWidget {
  const _BrowseFooter({required this.count, required this.onOpen});

  final int count;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final open = onOpen;
    return SizedBox(
      height: threadFooter,
      child: Row(
        children: [
          if (count > 0)
            Expanded(
              child: Text(
                FamilyThreadCopy.photoCount(count),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.sourceSans3(
                  fontSize: threadChipLabel,
                  height: 1,
                  color: albumInkDim,
                ),
              ),
            )
          else
            const Spacer(),
          if (open != null) _OpenStoryButton(onPressed: open, arrow: true),
        ],
      ),
    );
  }
}
