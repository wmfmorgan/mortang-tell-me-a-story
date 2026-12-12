part of 'story_card.dart';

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

  static double widthFor({required double column, required bool singleSide}) {
    if (singleSide) {
      return cardWidth(column, max: threadExpandedCardMax, singleSide: true);
    }
    return threadExpandedCardMax;
  }

  @override
  Widget build(BuildContext context) {
    final pad = singleSide ? threadExpandedPadSingle : threadExpandedPad;
    final radius = BorderRadius.circular(albumCardRadius);
    final contentWidth = (width - pad * 2).clamp(0.0, double.infinity);
    return CardSlot(
      width: width,
      child: Container(
        key: const Key('thread-expanded-card'),
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(color: albumPaleRose, borderRadius: radius),
        foregroundDecoration: BoxDecoration(
          borderRadius: radius,
          border: Border.all(color: albumTerracotta),
        ),
        padding: EdgeInsets.all(pad),
        child: _ExpandedBody(card: this, contentWidth: contentWidth),
      ),
    );
  }
}

class _ExpandedBody extends StatefulWidget {
  const _ExpandedBody({required this.card, required this.contentWidth});

  final ExpandedCard card;
  final double contentWidth;

  @override
  State<_ExpandedBody> createState() => _ExpandedBodyState();
}

class _ExpandedBodyState extends State<_ExpandedBody> {
  var _coverQuote = false;

  ExpandedCard get card => widget.card;

  void _setCoverQuote(bool showing) {
    if (!mounted || _coverQuote == showing) return;
    setState(() => _coverQuote = showing);
  }

  double get _photoCapHeight {
    final natural = widget.contentWidth / threadPhotoAspect;
    if (card.areaHeight <= 0) return natural;
    return math.min(natural, card.areaHeight * threadPhotoCapFraction);
  }

  @override
  Widget build(BuildContext context) {
    final story = card.story;
    final noPhoto =
        card.photos == null || card.cache == null || story.photoPaths.isEmpty;
    final body = story.body?.trim() ?? '';
    final quote = noPhoto || _coverQuote;
    final excerpt = quote && QuoteCard.remainder(body).isEmpty ? '' : body;
    final line = QuoteCard.firstLine(body);
    final showArt = !noPhoto || line.isNotEmpty;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showArt) _art(story, line, noPhoto),
        if (showArt) const SizedBox(height: threadAfterPhoto),
        threadTap(_facts(story, excerpt), card.onCard),
        const SizedBox(height: threadBeforeDivider),
        cardDivider,
        _footer(story),
      ],
    );
  }

  Widget _art(Story story, String line, bool noPhoto) {
    if (noPhoto) {
      return KeyedSubtree(
        key: const Key('expanded-photo'),
        child: _quote(line),
      );
    }
    final gateway = card.photos!;
    final store = card.cache!;
    final child = story.photoPaths.length == 1
        ? PhotoCover(
            story: story,
            photos: gateway,
            cache: store,
            line: line,
            onQuote: _setCoverQuote,
            layoutHeight: _photoCapHeight,
            maxWidth: widget.contentWidth,
          )
        : Center(
            child: PhotoFan(
              story: story,
              photos: gateway,
              cache: store,
              width: fanFrontWidth(
                contentWidth: widget.contentWidth,
                areaHeight: card.areaHeight,
              ),
            ),
          );
    return KeyedSubtree(key: const Key('expanded-photo'), child: child);
  }

  Widget _quote(String line) {
    return ExcludeSemantics(
      child: ColoredBox(
        color: albumParchment,
        child: QuoteCard(line: line),
      ),
    );
  }

  Widget _facts(Story story, String excerpt) {
    final title = story.title?.trim() ?? '';
    return Semantics(
      label: card.semanticsLabel,
      excludeSemantics: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _date(story),
          if (title.isNotEmpty) ...[
            const SizedBox(height: threadDateGap),
            _title(title),
          ],
          if (excerpt.isNotEmpty) ...[
            const SizedBox(height: threadDateGap),
            _excerpt(excerpt),
          ],
          if (_hasChips(story)) ...[
            const SizedBox(height: threadBeforeDivider),
            _chips(story),
          ],
        ],
      ),
    );
  }

  Widget _date(Story story) {
    return Text(
      storyDateLabelFor(story).toUpperCase(),
      key: const Key('thread-year'),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: GoogleFonts.sourceSans3(
        fontSize: threadDateSize,
        fontWeight: FontWeight.w600,
        letterSpacing: 1,
        color: albumInkDim,
      ),
    );
  }

  Widget _title(String title) {
    return Text(
      title,
      maxLines: threadExpandedTitleLines,
      overflow: TextOverflow.ellipsis,
      style: GoogleFonts.newsreader(
        fontSize: card.singleSide
            ? threadExpandedTitleSingle
            : threadExpandedTitle,
        fontWeight: FontWeight.w600,
        color: card.ink,
      ),
    );
  }

  Widget _excerpt(String excerpt) {
    return Text(
      excerpt,
      key: const Key('expanded-excerpt'),
      maxLines: threadExcerptLines,
      overflow: TextOverflow.ellipsis,
      style: GoogleFonts.literata(
        fontSize: threadExcerpt,
        fontStyle: FontStyle.italic,
        height: threadExcerptHeight,
        color: albumInk,
      ),
    );
  }

  Widget _chips(Story story) {
    return CardChips(
      people: [for (final person in story.people) person.name],
      place: story.placeLabel,
      maxWidth: widget.contentWidth,
    );
  }

  Widget _footer(Story story) {
    final open = card.onOpen;
    final count = story.photoPaths.length;
    return Row(
      children: [
        if (count > 0)
          Expanded(
            child: ExcludeSemantics(
              child: Text(
                FamilyThreadCopy.photoCount(count),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: cardPhotoCountStyle(),
              ),
            ),
          )
        else
          const Spacer(),
        if (open != null)
          _OpenStoryButton(onPressed: open, arrow: true, filled: true),
      ],
    );
  }
}

bool _hasChips(Story story) {
  final place = story.placeLabel?.trim() ?? '';
  if (place.isNotEmpty) return true;
  return story.people.any((person) => person.name.trim().isNotEmpty);
}
