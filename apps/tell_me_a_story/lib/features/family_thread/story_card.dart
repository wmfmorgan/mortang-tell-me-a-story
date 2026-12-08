import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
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

  /// Single-side column. Browse then uses the full column instead of the 280 to 360 clamp.
  final bool phone;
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

double _browseCardWidth(double column, {required bool singleSide}) {
  final width = math.max(0.0, column);
  if (singleSide || width <= threadBrowseCardMax) return width;
  return threadBrowseCardMax;
}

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
    if (!showBody) return _browse(context);
    if (phone) return _phoneCard(context, math.max(0.0, columnWidth));
    final width = math.max(0.0, columnWidth - _cardEdgePad);
    return Padding(
      padding: const EdgeInsets.only(right: _cardEdgePad),
      child: _row(context, BoxConstraints(maxWidth: width)),
    );
  }

  Widget _browse(BuildContext context) {
    final width = _browseCardWidth(columnWidth, singleSide: phone);
    final radius = BorderRadius.circular(albumCardRadius);
    final art = ExcludeSemantics(child: _browseArt());
    return _CardSlot(
      width: width,
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(color: albumPaleRose, borderRadius: radius),
        foregroundDecoration: BoxDecoration(
          borderRadius: radius,
          border: Border.all(color: albumTerracotta),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [art, _browseCopy(context, width)],
        ),
      ),
    );
  }

  Widget _browseArt() {
    final line = QuoteCard.firstLine(story.body);
    final gateway = photos;
    final store = cache;
    if (story.photoPaths.isEmpty || gateway == null || store == null) {
      return _quoteArt(line);
    }
    return PhotoCover(
      story: story,
      photos: gateway,
      cache: store,
      line: line,
      onQuote: _setCoverQuote,
    );
  }

  Widget _quoteArt(String line) {
    return AspectRatio(
      aspectRatio: 4 / 3,
      child: ColoredBox(
        color: albumParchment,
        child: QuoteCard(line: line),
      ),
    );
  }

  Widget _browseCopy(BuildContext context, double width) {
    return Padding(
      padding: const EdgeInsets.all(threadBodyPad),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _browseFacts(context, width),
          const SizedBox(height: threadBeforeDivider),
          const ColoredBox(
            color: albumPillBorder,
            child: SizedBox(height: threadDivider),
          ),
          _browseFooter(context),
        ],
      ),
    );
  }

  Widget _browseFacts(BuildContext context, double width) {
    return Semantics(
      label: semanticsLabel,
      excludeSemantics: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _browseDate(context),
          const SizedBox(height: threadDateGap),
          _browseTitle(context),
          const SizedBox(height: threadBeforeDivider),
          CardChips(
            people: [for (final person in story.people) person.name],
            place: story.placeLabel,
            maxWidth: math.max(0, width - threadBodyPad * 2),
          ),
          if (moreLabel != null) _browseMore(context),
        ],
      ),
    );
  }

  Widget _browseDate(BuildContext context) {
    return threadTap(
      Text(
        storyDateLabelFor(story),
        key: const Key('thread-year'),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: GoogleFonts.sourceSans3(
          fontSize: threadDateSize,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.5,
          color: albumInkDim,
        ),
      ),
      onYear ?? onCard,
    );
  }

  Widget _browseTitle(BuildContext context) {
    final title = story.title?.trim() ?? '';
    if (title.isEmpty) return const SizedBox.shrink();
    return threadTap(
      Text(
        title,
        maxLines: threadBrowseTitleLines,
        overflow: TextOverflow.ellipsis,
        style: GoogleFonts.newsreader(
          fontSize: threadBrowseTitle,
          fontWeight: FontWeight.w400,
          height: threadBrowseTitleHeight,
          color: ink,
        ),
      ),
      onCard,
    );
  }

  Widget _browseMore(BuildContext context) {
    return threadTap(
      SizedBox(
        height: threadFooter,
        child: Align(
          alignment: Alignment.centerLeft,
          child: Text(
            moreLabel!,
            key: const Key('thread-more'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.sourceSans3(
              fontSize: threadChipLabel,
              fontWeight: FontWeight.w600,
              color: albumTerracotta,
            ),
          ),
        ),
      ),
      onMore,
    );
  }

  Widget _browseFooter(BuildContext context) {
    final count = story.photoPaths.length;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: threadFooter),
      child: Row(
        children: [
          if (count > 0)
            Expanded(child: ExcludeSemantics(child: _photoCount(count)))
          else
            const Spacer(),
          if (onOpen != null) _OpenStoryButton(onPressed: onOpen!, arrow: true),
        ],
      ),
    );
  }

  Widget _photoCount(int count) {
    return Text(
      FamilyThreadCopy.photoCount(count),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: GoogleFonts.sourceSans3(
        fontSize: threadChipLabel,
        color: albumInkDim,
      ),
    );
  }

  Widget _phoneCard(BuildContext context, double width) {
    if (story.photoPaths.isEmpty) {
      return SizedBox(width: width, child: _readQuote(context));
    }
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
    if (story.photoPaths.isEmpty) return _readQuote(context);
    final slot = _slot(constraints);
    return Row(
      children: [
        SizedBox(width: slot.width, height: slot.height, child: _art()),
        Expanded(child: _copy(context)),
        if (onOpen != null) _OpenStoryButton(onPressed: onOpen!),
      ],
    );
  }

  Widget _readQuote(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _CompactQuote(line: QuoteCard.firstLine(story.body)),
        _copy(context),
        if (onOpen != null)
          Align(
            alignment: Alignment.centerRight,
            child: _OpenStoryButton(onPressed: onOpen!),
          ),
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
          _date(context),
          _title(context),
          _body(context),
          _places(context),
        ],
      ),
    );
  }

  Widget _date(BuildContext context) {
    return threadTap(
      Text(
        storyDateLabelFor(story),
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
        maxLines: 3,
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

/// Read compact quote. Decorative, like Browse art: the card label speaks.
class _CompactQuote extends StatelessWidget {
  const _CompactQuote({required this.line});

  final String line;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Padding(
        padding: const EdgeInsets.all(threadBodyPad),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('“', style: _compactQuoteMark),
            if (line.isNotEmpty)
              Expanded(
                child: Text(
                  line,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: _compactQuoteLine,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

final _compactQuoteMark = GoogleFonts.newsreader(
  color: albumTerracotta,
  fontSize: threadQuoteMark,
  height: 1,
  fontWeight: FontWeight.w600,
);

final _compactQuoteLine = GoogleFonts.literata(
  color: albumInk,
  fontSize: threadCompactQuote,
  fontStyle: FontStyle.italic,
);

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
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onKeyEvent: _keepArrows,
      child: Container(
        key: const Key('open-story-ring'),
        padding: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(albumCardRadius),
          border: Border.all(
            color: ring ? albumTerracotta : albumBackdropClear,
            width: 2,
          ),
        ),
        child: TextButton(
          key: const Key('open-story'),
          focusNode: _node,
          onPressed: widget.onPressed,
          style: TextButton.styleFrom(
            minimumSize: const Size(44, 44),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            foregroundColor: albumTerracotta,
          ),
          child: widget.arrow
              ? const _OpenStoryLabel()
              : const Text(FamilyThreadCopy.openStory),
        ),
      ),
    );
  }
}

class _OpenStoryLabel extends StatelessWidget {
  const _OpenStoryLabel();

  @override
  Widget build(BuildContext context) {
    return const Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(FamilyThreadCopy.openStory),
        SizedBox(width: 4),
        Icon(Icons.arrow_forward, size: 16),
      ],
    );
  }
}

class _CardSlot extends SingleChildRenderObjectWidget {
  const _CardSlot({required this.width, required super.child});

  final double width;

  @override
  RenderObject createRenderObject(BuildContext context) {
    return _RenderCardSlot(width);
  }

  @override
  void updateRenderObject(BuildContext context, _RenderCardSlot render) {
    render.width = width;
  }
}

class _RenderCardSlot extends RenderProxyBox {
  _RenderCardSlot(this._width);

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
