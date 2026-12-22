import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/theme/album_theme.dart';
import '../../data/photos_api.dart';
import '../../data/stories_api.dart';
import 'thread_filter.dart';
import 'thread_photo.dart';
import 'thread_photo_cache.dart';
import 'thread_row_metrics.dart';

const _gutter = 2.0;
const _ring = 2.0;

class DecadeMosaic extends StatelessWidget {
  const DecadeMosaic({
    super.key,
    required this.stories,
    required this.filter,
    required this.diameter,
    this.photos,
    this.cache,
  });

  final List<Story> stories;
  final ThreadFilter filter;
  final double diameter;
  final PhotosGateway Function()? photos;
  final ThreadPhotoCache? cache;

  @override
  Widget build(BuildContext context) {
    final matched = [
      for (final story in stories)
        if (filter.matches(story)) story,
    ];
    return SizedBox(
      width: diameter,
      height: diameter,
      child: DecoratedBox(
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          border: Border.fromBorderSide(
            BorderSide(color: albumTerracotta, width: _ring),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(_ring),
          child: ClipOval(child: _split(_cells(matched))),
        ),
      ),
    );
  }

  List<Widget> _cells(List<Story> stories) {
    final shown = stories.length > 4 ? stories.sublist(0, 3) : stories;
    final cells = [for (final story in shown) _tile(story, stories.length)];
    // P4a acceptance "6 stories with +2": +N is the count past four.
    if (stories.length > 4) cells.add(_more(stories.length - 4));
    return cells;
  }

  Widget _tile(Story story, int count) {
    final mark = ThreadInitialMark(
      letter: threadInitial(story),
      fontSize: count == 1 ? threadInitialFontSize : threadMosaicTileFontSize,
    );
    final lead = threadLeadPhoto(story);
    final photos = this.photos;
    final cache = this.cache;
    final child = lead == null || photos == null || cache == null
        ? mark
        : ThreadPhoto(
            photos: photos(),
            cache: cache,
            path: lead.path,
            editVersion: lead.version,
            displayPx: count == 1 ? diameter.round() : diameter.round() ~/ 2,
            fallback: (_) => mark,
          );
    return KeyedSubtree(key: const Key('decade-mosaic-tile'), child: child);
  }

  Widget _more(int extra) {
    return ColoredBox(
      key: const Key('decade-mosaic-more'),
      color: albumPaleRose,
      child: Center(
        child: Text(
          '+$extra',
          style: GoogleFonts.sourceSans3(
            color: albumInk,
            fontSize: threadChipLabel,
            fontWeight: FontWeight.w600,
            height: 1,
          ),
        ),
      ),
    );
  }
}

Widget _split(List<Widget> cells) {
  return switch (cells.length) {
    0 => const ColoredBox(color: albumBlush),
    1 => cells[0],
    2 => _pair(cells[0], cells[1]),
    3 => _stack(_pair(cells[0], cells[1]), cells[2]),
    _ => _stack(_pair(cells[0], cells[1]), _pair(cells[2], cells[3])),
  };
}

Widget _pair(Widget left, Widget right) {
  return Row(
    children: [
      Expanded(child: left),
      const SizedBox(
        width: _gutter,
        child: ColoredBox(color: albumParchment),
      ),
      Expanded(child: right),
    ],
  );
}

Widget _stack(Widget top, Widget bottom) {
  return Column(
    children: [
      Expanded(child: top),
      const SizedBox(
        height: _gutter,
        child: ColoredBox(color: albumParchment),
      ),
      Expanded(child: bottom),
    ],
  );
}
