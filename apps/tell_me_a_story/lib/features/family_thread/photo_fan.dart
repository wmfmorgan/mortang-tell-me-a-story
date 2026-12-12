import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/theme/album_theme.dart';
import '../../data/photos_api.dart';
import '../../data/stories_api.dart';
import 'family_thread_copy.dart';
import 'thread_photo.dart';
import 'thread_photo_cache.dart';
import 'thread_row_metrics.dart';

const _mat = 6.0;
const _chipInset = 8.0;

double fanFrontWidth({
  required double contentWidth,
  required double areaHeight,
}) {
  final maxFromContent = math.max(0.0, contentWidth - threadFanBoxExtra);
  var width = math.min(maxFromContent, threadFanMax);
  if (areaHeight > 0) {
    final fromHeight = areaHeight * threadPhotoCapFraction * threadPhotoAspect;
    width = math.min(width, fromHeight);
  }
  width = math.min(width, maxFromContent);
  if (maxFromContent >= threadFanMin) {
    width = math.max(width, threadFanMin);
  }
  return width;
}

class PhotoFan extends StatelessWidget {
  const PhotoFan({
    super.key,
    required this.story,
    required this.photos,
    required this.cache,
    required this.width,
  });

  final Story story;
  final PhotosGateway Function() photos;
  final ThreadPhotoCache cache;

  /// Front print width in logical pixels.
  final double width;

  @override
  Widget build(BuildContext context) {
    final count = story.photoPaths.length;
    final shown = count < 3 ? count : 3;
    final alt = FamilyThreadCopy.fanAlt(story.title ?? '', count);
    final layout = _FanLayout(width);
    return Semantics(
      label: alt.isEmpty ? null : alt,
      excludeSemantics: true,
      child: SizedBox(
        width: layout.boxWidth,
        height: layout.boxHeight,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            for (var i = shown - 1; i >= 1; i--) _at(layout, i),
            _at(layout, 0),
            if (count > 3) _chip(layout, count - 3),
          ],
        ),
      ),
    );
  }

  Widget _at(_FanLayout layout, int index) {
    final place = layout.place(index);
    return Positioned(
      left: place.dx,
      top: place.dy,
      width: layout.width,
      height: layout.height,
      child: Transform.rotate(
        angle: place.turns,
        child: _FanPrint(
          story: story,
          index: index,
          photos: photos,
          cache: cache,
          photoWidth: layout.width - _mat * 2,
        ),
      ),
    );
  }

  Widget _chip(_FanLayout layout, int extra) {
    return Positioned(
      right: layout.chipRight,
      bottom: layout.chipBottom,
      child: _FanChip(extra: extra),
    );
  }
}

class _FanLayout {
  const _FanLayout(this.width);

  final double width;

  double get height => width * 3 / 4;

  double get shiftX =>
      math.max(threadFanShiftMinX, width * threadFanShiftFracX);

  double get shiftY =>
      math.max(threadFanShiftMinY, width * threadFanShiftFracY);

  double get boxWidth => width + threadFanBoxExtra;

  double get boxHeight => height + threadFanBoxExtra;

  double get _frontLeft => (boxWidth - width) / 2;

  double get _frontTop => (boxHeight - height + shiftY) / 2;

  ({double dx, double dy, double turns}) place(int index) {
    if (index == 0) {
      return (dx: _frontLeft, dy: _frontTop, turns: 0);
    }
    final left = index == 1;
    return (
      dx: left ? _frontLeft - shiftX : _frontLeft + shiftX,
      dy: _frontTop - shiftY,
      turns: (left ? -6 : 5) * math.pi / 180,
    );
  }

  double get chipRight => (boxWidth - width) / 2 + _mat + _chipInset;

  double get chipBottom =>
      (boxHeight - height - shiftY) / 2 + _mat + _chipInset;
}

class _FanPrint extends StatelessWidget {
  const _FanPrint({
    required this.story,
    required this.index,
    required this.photos,
    required this.cache,
    required this.photoWidth,
  });

  final Story story;
  final int index;
  final PhotosGateway Function() photos;
  final ThreadPhotoCache cache;
  final double photoWidth;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: albumParchment,
        border: Border.all(color: albumPillBorder),
      ),
      child: Padding(
        padding: const EdgeInsets.all(_mat),
        child: ThreadPhoto(
          photos: photos(),
          cache: cache,
          path: story.photoPaths[index],
          editVersion: threadPhotoVersion(story, index),
          displayPx: photoWidth.round(),
          fallback: (_) => const ColoredBox(color: albumParchment),
        ),
      ),
    );
  }
}

class _FanChip extends StatelessWidget {
  const _FanChip({required this.extra});

  final int extra;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      key: const Key('photo-fan-chip'),
      decoration: BoxDecoration(
        color: albumParchment,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        child: Text(
          '+$extra',
          maxLines: 1,
          softWrap: false,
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
