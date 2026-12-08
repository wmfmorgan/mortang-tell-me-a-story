part of 'story_card.dart';

const _photoRadius = 8.0;

/// Vertical padding around the 44-tall stadium. The border paints inside it.
const _openChrome = 4.0;

class ExpandedCard extends StatelessWidget {
  const ExpandedCard({
    super.key,
    required this.story,
    required this.ink,
    required this.width,
    required this.singleSide,
    required this.areaHeight,
    required this.semanticsLabel,
    this.onCard,
    this.onOpen,
    this.photos,
    this.cache,
  });

  final Story story;
  final Color ink;
  final double width;
  final bool singleSide;
  final double areaHeight;
  final String semanticsLabel;
  final VoidCallback? onCard;
  final VoidCallback? onOpen;
  final PhotosGateway Function()? photos;
  final ThreadPhotoCache? cache;

  static double widthFor({
    required double column,
    required double areaWidth,
    required bool singleSide,
  }) {
    if (singleSide || areaWidth <= 0) {
      return cardWidth(
        column,
        max: threadExpandedCardMax,
        singleSide: singleSide,
      );
    }
    return (areaWidth - threadExpandedWidthInset).clamp(
      threadExpandedCardMin,
      threadExpandedCardMax,
    );
  }

  static double topPad(double cardHeight, double areaHeight) {
    if (areaHeight <= 0) return threadExpandedLead;
    final over = cardHeight - (areaHeight - threadAreaCap);
    if (over <= 0) return threadExpandedLead;
    return threadExpandedLead + over;
  }

  static _Frame measure({
    required Story story,
    required double width,
    required bool singleSide,
    required double areaHeight,
    required TextScaler scaler,
    required TextDirection direction,
    required bool hasGateway,
    required bool hasOpen,
  }) {
    return _measure(
      story: story,
      width: width,
      singleSide: singleSide,
      areaHeight: areaHeight,
      scaler: scaler,
      direction: direction,
      hasGateway: hasGateway,
      hasOpen: hasOpen,
    );
  }

  @override
  Widget build(BuildContext context) {
    final frame = measure(
      story: story,
      width: width,
      singleSide: singleSide,
      areaHeight: areaHeight,
      scaler: MediaQuery.textScalerOf(context),
      direction: Directionality.of(context),
      hasGateway: photos != null && cache != null,
      hasOpen: onOpen != null,
    );
    final radius = BorderRadius.circular(albumCardRadius);
    return CardSlot(
      width: width,
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(color: albumPaleRose, borderRadius: radius),
        foregroundDecoration: BoxDecoration(
          borderRadius: radius,
          border: Border.all(color: albumTerracotta),
        ),
        child: Padding(
          padding: EdgeInsets.all(_pad(singleSide)),
          child: _ExpandedColumn(
            story: story,
            ink: ink,
            frame: frame,
            content: _content(width, singleSide),
            singleSide: singleSide,
            semanticsLabel: semanticsLabel,
            onCard: onCard,
            onOpen: onOpen,
            photos: photos,
            cache: cache,
          ),
        ),
      ),
    );
  }
}

class _ExpandedColumn extends StatefulWidget {
  const _ExpandedColumn({
    required this.story,
    required this.ink,
    required this.frame,
    required this.content,
    required this.singleSide,
    required this.semanticsLabel,
    required this.onCard,
    required this.onOpen,
    required this.photos,
    required this.cache,
  });

  final Story story;
  final Color ink;
  final _Frame frame;
  final double content;
  final bool singleSide;
  final String semanticsLabel;
  final VoidCallback? onCard;
  final VoidCallback? onOpen;
  final PhotosGateway Function()? photos;
  final ThreadPhotoCache? cache;

  @override
  State<_ExpandedColumn> createState() => _ExpandedColumnState();
}

class _ExpandedColumnState extends State<_ExpandedColumn> {
  var _coverQuote = false;

  void _setCoverQuote(bool showing) {
    if (!mounted || _coverQuote == showing) return;
    setState(() => _coverQuote = showing);
  }

  @override
  Widget build(BuildContext context) {
    final excerpt = _excerptText(
      widget.story,
      widget.frame.quote || _coverQuote,
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.frame.photoHeight > 0)
          _ExpandedArt(host: widget, onQuote: _setCoverQuote),
        if (widget.frame.photoHeight > 0)
          const SizedBox(height: threadAfterPhoto),
        threadTap(
          _ExpandedFacts(
            story: widget.story,
            ink: widget.ink,
            content: widget.content,
            singleSide: widget.singleSide,
            excerpt: excerpt,
            lines: widget.frame.excerptLines,
            semanticsLabel: widget.semanticsLabel,
          ),
          widget.onCard,
        ),
        const SizedBox(height: threadBeforeDivider),
        cardDivider,
        _ExpandedFooter(story: widget.story, onOpen: widget.onOpen),
      ],
    );
  }
}

class _ExpandedArt extends StatelessWidget {
  const _ExpandedArt({required this.host, required this.onQuote});

  final _ExpandedColumn host;
  final ValueChanged<bool> onQuote;

  @override
  Widget build(BuildContext context) {
    final frame = host.frame;
    return Align(
      child: SizedBox(
        key: const Key('expanded-photo'),
        width: frame.photoWidth,
        height: frame.photoHeight,
        child: _art(),
      ),
    );
  }

  Widget _art() {
    final line = QuoteCard.firstLine(host.story.body);
    final gateway = host.photos;
    final store = host.cache;
    if (host.frame.quote || gateway == null || store == null) {
      return _quoteBox(line);
    }
    if (host.story.photoPaths.length == 1) {
      return _cover(gateway, store, line);
    }
    return PhotoFan(
      story: host.story,
      photos: gateway,
      cache: store,
      frontWidth: host.frame.photoWidth - threadFanBoxExtra,
    );
  }

  Widget _cover(
    PhotosGateway Function() gateway,
    ThreadPhotoCache store,
    String line,
  ) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(_photoRadius),
      child: ThreadPhoto(
        photos: gateway(),
        cache: store,
        path: host.story.photoPaths.first,
        editVersion: threadPhotoVersion(host.story, 0),
        displayPx: host.frame.photoWidth.round(),
        fallback: (_) => _FailedQuote(line: line, onQuote: onQuote),
      ),
    );
  }

  Widget _quoteBox(String line) {
    return ExcludeSemantics(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(_photoRadius),
        child: ColoredBox(
          color: albumParchment,
          child: QuoteCard(line: line),
        ),
      ),
    );
  }
}

class _FailedQuote extends StatefulWidget {
  const _FailedQuote({required this.line, required this.onQuote});

  final String line;
  final ValueChanged<bool> onQuote;

  @override
  State<_FailedQuote> createState() => _FailedQuoteState();
}

class _FailedQuoteState extends State<_FailedQuote> {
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
    WidgetsBinding.instance.addPostFrameCallback((_) => report(showing));
  }

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(_photoRadius),
        child: ColoredBox(
          color: albumParchment,
          child: QuoteCard(line: widget.line),
        ),
      ),
    );
  }
}

class _ExpandedFacts extends StatelessWidget {
  const _ExpandedFacts({
    required this.story,
    required this.ink,
    required this.content,
    required this.singleSide,
    required this.excerpt,
    required this.lines,
    required this.semanticsLabel,
  });

  final Story story;
  final Color ink;
  final double content;
  final bool singleSide;
  final String excerpt;
  final int lines;
  final String semanticsLabel;

  @override
  Widget build(BuildContext context) {
    final title = story.title?.trim() ?? '';
    return Semantics(
      label: semanticsLabel,
      excludeSemantics: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            storyDateLabelFor(story).toUpperCase(),
            key: const Key('thread-year'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: _dateStyle(),
          ),
          if (title.isNotEmpty) const SizedBox(height: threadDateGap),
          if (title.isNotEmpty) _title(title),
          if (excerpt.isNotEmpty) const SizedBox(height: threadDateGap),
          if (excerpt.isNotEmpty) _body(excerpt),
          if (_hasChips(story)) const SizedBox(height: threadBeforeDivider),
          if (_hasChips(story))
            CardChips(
              people: [for (final person in story.people) person.name],
              place: story.placeLabel,
              maxWidth: content,
            ),
        ],
      ),
    );
  }

  Widget _title(String title) {
    return Text(
      title,
      maxLines: threadExpandedTitleLines,
      overflow: TextOverflow.ellipsis,
      style: _titleStyle(singleSide, ink),
    );
  }

  Widget _body(String excerpt) {
    return Text(
      excerpt,
      key: const Key('expanded-excerpt'),
      maxLines: lines,
      overflow: TextOverflow.ellipsis,
      style: _excerptStyle(),
    );
  }
}

class _ExpandedFooter extends StatelessWidget {
  const _ExpandedFooter({required this.story, required this.onOpen});

  final Story story;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final count = story.photoPaths.length;
    final open = onOpen;
    return Row(
      children: [
        if (count > 0)
          Expanded(child: ExcludeSemantics(child: _count(count)))
        else
          const Spacer(),
        if (open != null)
          _OpenStoryButton(onPressed: open, arrow: true, filled: true),
      ],
    );
  }

  Widget _count(int count) {
    return Text(
      FamilyThreadCopy.photoCount(count),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: cardPhotoCountStyle(),
    );
  }
}

class _Frame {
  const _Frame({
    required this.photoWidth,
    required this.photoHeight,
    required this.excerptLines,
    required this.quote,
    required this.cardHeight,
  });

  final double photoWidth;
  final double photoHeight;
  final int excerptLines;
  final bool quote;
  final double cardHeight;
}

_Frame _measure({
  required Story story,
  required double width,
  required bool singleSide,
  required double areaHeight,
  required TextScaler scaler,
  required TextDirection direction,
  required bool hasGateway,
  required bool hasOpen,
}) {
  final pad = _pad(singleSide);
  final content = _content(width, singleSide);
  final photos = story.photoPaths.length;
  final quote = photos == 0 || !hasGateway;
  final line = QuoteCard.firstLine(story.body);
  final show = !(quote && line.isEmpty);
  final natural = show
      ? _naturalPhoto(content, areaHeight, quote ? 1 : photos)
      : (width: 0.0, height: 0.0);
  return _fit(
    story: story,
    content: content,
    pad: pad,
    natural: natural,
    photos: quote ? 1 : photos,
    areaHeight: areaHeight,
    scaler: scaler,
    direction: direction,
    quote: quote && line.isNotEmpty,
    hasOpen: hasOpen,
    singleSide: singleSide,
  );
}

_Frame _fit({
  required Story story,
  required double content,
  required double pad,
  required ({double width, double height}) natural,
  required int photos,
  required double areaHeight,
  required TextScaler scaler,
  required TextDirection direction,
  required bool quote,
  required bool hasOpen,
  required bool singleSide,
}) {
  final lines = _excerptText(story, quote).isEmpty ? 0 : threadExcerptLines;
  final height = _cardHeight(
    story: story,
    content: content,
    pad: pad,
    photo: natural.height,
    lines: lines,
    quote: quote,
    hasOpen: hasOpen,
    singleSide: singleSide,
    scaler: scaler,
    direction: direction,
  );
  final cap = areaHeight <= 0 ? double.infinity : areaHeight - threadAreaCap;
  if (height <= cap) {
    return _frame(natural, lines, quote, height);
  }
  return _capped(
    story: story,
    content: content,
    pad: pad,
    natural: natural,
    photos: photos,
    lines: lines,
    height: height,
    cap: cap,
    quote: quote,
    hasOpen: hasOpen,
    singleSide: singleSide,
    scaler: scaler,
    direction: direction,
  );
}

_Frame _frame(
  ({double width, double height}) photo,
  int lines,
  bool quote,
  double height,
) {
  return _Frame(
    photoWidth: photo.width,
    photoHeight: photo.height,
    excerptLines: lines,
    quote: quote,
    cardHeight: height,
  );
}

_Frame _capped({
  required Story story,
  required double content,
  required double pad,
  required ({double width, double height}) natural,
  required int photos,
  required int lines,
  required double height,
  required double cap,
  required bool quote,
  required bool hasOpen,
  required bool singleSide,
  required TextScaler scaler,
  required TextDirection direction,
}) {
  var photo = natural;
  var nextLines = lines;
  var next = height;
  if (photo.height > 0) {
    photo = _shrinkPhoto(photo, photos, height, cap);
    next = _cardHeight(
      story: story,
      content: content,
      pad: pad,
      photo: photo.height,
      lines: nextLines,
      quote: quote,
      hasOpen: hasOpen,
      singleSide: singleSide,
      scaler: scaler,
      direction: direction,
    );
  }
  if (next > cap && nextLines > threadExcerptLinesShrunk) {
    nextLines = threadExcerptLinesShrunk;
    next = _cardHeight(
      story: story,
      content: content,
      pad: pad,
      photo: photo.height,
      lines: nextLines,
      quote: quote,
      hasOpen: hasOpen,
      singleSide: singleSide,
      scaler: scaler,
      direction: direction,
    );
  }
  return _frame(photo, nextLines, quote, next);
}

({double width, double height}) _shrinkPhoto(
  ({double width, double height}) photo,
  int photos,
  double height,
  double cap,
) {
  final floor = photos >= 2
      ? threadPhotoMin + threadFanBoxExtra
      : threadPhotoMin;
  final room = cap - (height - photo.height);
  final next = room < floor ? floor : room;
  if (next >= photo.height) return photo;
  if (photos <= 1) return (width: next * 4 / 3, height: next);
  final frontH = math.max(0.0, next - threadFanBoxExtra);
  final frontW = frontH * 4 / 3;
  return (
    width: frontW + threadFanBoxExtra,
    height: frontH + threadFanBoxExtra,
  );
}

({double width, double height}) _naturalPhoto(
  double content,
  double areaHeight,
  int photos,
) {
  if (photos <= 1) return _coverPhoto(content, areaHeight);
  return _fanPhoto(content, areaHeight);
}

({double width, double height}) _coverPhoto(double content, double areaHeight) {
  final cap = areaHeight <= 0
      ? double.infinity
      : areaHeight * threadPhotoCapFraction;
  var width = content;
  var height = width * 3 / 4;
  if (height > cap) {
    height = cap;
    width = height * 4 / 3;
  }
  return (width: width, height: height);
}

({double width, double height}) _fanPhoto(double content, double areaHeight) {
  final byHeight = areaHeight <= 0
      ? double.infinity
      : areaHeight * threadPhotoCapFraction * 4 / 3;
  final room = math.max(0.0, content - threadFanBoxExtra);
  var front = math.min(room, threadFanMax);
  if (byHeight < front) front = byHeight;
  if (front < threadFanMin) front = math.min(threadFanMin, room);
  if (front < 0) front = 0;
  return (
    width: front + threadFanBoxExtra,
    height: front * 3 / 4 + threadFanBoxExtra,
  );
}

double _cardHeight({
  required Story story,
  required double content,
  required double pad,
  required double photo,
  required int lines,
  required bool quote,
  required bool hasOpen,
  required bool singleSide,
  required TextScaler scaler,
  required TextDirection direction,
}) {
  var height = pad * 2;
  if (photo > 0) height += photo + threadAfterPhoto;
  height += _dateBlock(story, content, scaler, direction);
  height += _titleBlock(
    story,
    singleSide: singleSide,
    content: content,
    scaler: scaler,
    direction: direction,
  );
  height += _excerptBlock(
    story,
    quote: quote,
    lines: lines,
    content: content,
    scaler: scaler,
    direction: direction,
  );
  if (_hasChips(story)) height += threadBeforeDivider + _chipBlock(scaler);
  height += threadBeforeDivider + threadDivider;
  height += _footerHeight(
    story,
    hasOpen: hasOpen,
    content: content,
    scaler: scaler,
    direction: direction,
  );
  return height;
}

double _dateBlock(
  Story story,
  double content,
  TextScaler scaler,
  TextDirection direction,
) {
  return _block(
    storyDateLabelFor(story).toUpperCase(),
    _dateStyle(),
    maxLines: 1,
    width: content,
    scaler: scaler,
    direction: direction,
  );
}

double _titleBlock(
  Story story, {
  required bool singleSide,
  required double content,
  required TextScaler scaler,
  required TextDirection direction,
}) {
  final title = story.title?.trim() ?? '';
  if (title.isEmpty) return 0;
  return threadDateGap +
      _block(
        title,
        _titleStyle(singleSide, albumInk),
        maxLines: threadExpandedTitleLines,
        width: content,
        scaler: scaler,
        direction: direction,
      );
}

double _excerptBlock(
  Story story, {
  required bool quote,
  required int lines,
  required double content,
  required TextScaler scaler,
  required TextDirection direction,
}) {
  final excerpt = _excerptText(story, quote);
  if (excerpt.isEmpty || lines <= 0) return 0;
  return threadDateGap +
      _block(
        excerpt,
        _excerptStyle(),
        maxLines: lines,
        width: content,
        scaler: scaler,
        direction: direction,
      );
}

double _footerHeight(
  Story story, {
  required bool hasOpen,
  required double content,
  required TextScaler scaler,
  required TextDirection direction,
}) {
  if (hasOpen) return threadFooter + _openChrome;
  return _countHeight(story, scaler, direction, content);
}

double _block(
  String text,
  TextStyle style, {
  required int maxLines,
  required double width,
  required TextScaler scaler,
  required TextDirection direction,
}) {
  if (text.isEmpty || width <= 0) return 0;
  final painter = TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: direction,
    textScaler: scaler,
    maxLines: maxLines,
    ellipsis: '…',
  )..layout(maxWidth: width);
  final height = painter.height;
  painter.dispose();
  return height;
}

double _chipBlock(TextScaler scaler) {
  return scaler.scale(28) * 2 + 8;
}

double _countHeight(
  Story story,
  TextScaler scaler,
  TextDirection direction,
  double width,
) {
  if (story.photoPaths.isEmpty) return 0;
  return _block(
    FamilyThreadCopy.photoCount(story.photoPaths.length),
    cardPhotoCountStyle(),
    maxLines: 1,
    width: width,
    scaler: scaler,
    direction: direction,
  );
}

String _excerptText(Story story, bool quote) {
  final body = story.body?.trim() ?? '';
  if (body.isEmpty) return '';
  if (quote && QuoteCard.remainder(body).isEmpty) return '';
  return body;
}

bool _hasChips(Story story) {
  final place = story.placeLabel?.trim() ?? '';
  if (place.isNotEmpty) return true;
  return story.people.any((person) => person.name.trim().isNotEmpty);
}

double _pad(bool singleSide) {
  return singleSide ? threadExpandedPadSingle : threadExpandedPad;
}

double _content(double width, bool singleSide) {
  return math.max(0.0, width - _pad(singleSide) * 2);
}

TextStyle _dateStyle() {
  return GoogleFonts.sourceSans3(
    fontSize: threadDateSize,
    fontWeight: FontWeight.w600,
    letterSpacing: 1,
    color: albumInkDim,
  );
}

TextStyle _titleStyle(bool singleSide, Color ink) {
  return GoogleFonts.newsreader(
    fontSize: singleSide ? threadExpandedTitleSingle : threadExpandedTitle,
    fontWeight: FontWeight.w600,
    color: ink,
  );
}

TextStyle _excerptStyle() {
  return GoogleFonts.literata(
    fontSize: threadExcerpt,
    fontStyle: FontStyle.italic,
    height: threadExcerptHeight,
    color: albumInk,
  );
}
