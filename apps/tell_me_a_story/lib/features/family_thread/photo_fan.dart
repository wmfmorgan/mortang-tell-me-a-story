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

const _frontW = 96.0;
const _frontH = 72.0;
const _shiftX = 12.0;
const _shiftY = 6.0;
const _bleed = 8.0;

/// The +n chip sits this far in from the front print's bottom-right.
const _chipFromRight = 36.0;
const _chipFromBottom = 20.0;

class PhotoFan extends StatelessWidget {
  const PhotoFan({
    super.key,
    required this.story,
    required this.photos,
    required this.cache,
    this.frontWidth,
  });

  final Story story;
  final PhotosGateway Function() photos;
  final ThreadPhotoCache cache;

  /// Null keeps the unfocused 96-wide fan. A value is the §7.1 front print.
  final double? frontWidth;

  static const designWidth = _bleed + _shiftX + _frontW + _shiftX + _bleed;
  static const designHeight = _bleed + _shiftY + _frontH + _bleed;

  @override
  Widget build(BuildContext context) {
    final geom = _geom(frontWidth);
    final count = story.photoPaths.length;
    final shown = count < 3 ? count : 3;
    final alt = FamilyThreadCopy.fanAlt(story.title ?? '', count);
    return Semantics(
      label: alt.isEmpty ? null : alt,
      excludeSemantics: true,
      child: SizedBox(
        width: geom.boxWidth,
        height: geom.boxHeight,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            for (var i = shown - 1; i >= 1; i--) _at(geom, i),
            _at(geom, 0),
            if (count > 3) _chip(geom, count - 3),
          ],
        ),
      ),
    );
  }

  Widget _at(_FanGeom geom, int index) {
    final place = _place(geom, index);
    return Positioned(
      left: place.dx,
      top: place.dy,
      width: geom.frontW,
      height: geom.frontH,
      child: Transform.rotate(
        angle: place.turns,
        child: _FanPrint(
          story: story,
          index: index,
          photos: photos,
          cache: cache,
          mat: geom.mat,
          displayPx: geom.frontW.round(),
        ),
      ),
    );
  }

  Widget _chip(_FanGeom geom, int extra) {
    if (geom.mat == 4) {
      return Positioned(
        left: _bleed + _shiftX + _frontW - _chipFromRight,
        top: _bleed + _shiftY + _frontH - _chipFromBottom,
        child: _FanChip(extra: extra),
      );
    }
    return Positioned(
      right: threadFanBoxExtra / 2 + 8,
      bottom: threadFanBoxExtra / 2 + 8,
      child: _FanChip(extra: extra),
    );
  }
}

class _FanGeom {
  const _FanGeom({
    required this.frontW,
    required this.frontH,
    required this.shiftX,
    required this.shiftY,
    required this.bleed,
    required this.mat,
  });

  final double frontW;
  final double frontH;
  final double shiftX;
  final double shiftY;
  final double bleed;
  final double mat;

  double get boxWidth {
    if (mat == 6) return frontW + threadFanBoxExtra;
    return bleed + shiftX + frontW + shiftX + bleed;
  }

  double get boxHeight {
    if (mat == 6) return frontH + threadFanBoxExtra;
    return bleed + shiftY + frontH + bleed;
  }
}

_FanGeom _geom(double? frontWidth) {
  final front = frontWidth;
  if (front == null) {
    return const _FanGeom(
      frontW: _frontW,
      frontH: _frontH,
      shiftX: _shiftX,
      shiftY: _shiftY,
      bleed: _bleed,
      mat: 4,
    );
  }
  return _FanGeom(
    frontW: front,
    frontH: front * 3 / 4,
    shiftX: math.max(12.0, front * 0.04),
    shiftY: math.max(6.0, front * 0.02),
    bleed: threadFanBoxExtra / 2,
    mat: 6,
  );
}

({double dx, double dy, double turns}) _place(_FanGeom geom, int index) {
  if (geom.mat == 6) return _fullPlace(geom, index);
  if (index == 0) {
    return (
      dx: geom.bleed + geom.shiftX,
      dy: geom.bleed + geom.shiftY,
      turns: 0,
    );
  }
  if (index == 1) {
    return (dx: geom.bleed, dy: geom.bleed, turns: -6 * math.pi / 180);
  }
  return (
    dx: geom.bleed + geom.shiftX * 2,
    dy: geom.bleed,
    turns: 5 * math.pi / 180,
  );
}

({double dx, double dy, double turns}) _fullPlace(_FanGeom geom, int index) {
  const edge = threadFanBoxExtra / 2;
  if (index == 0) return (dx: edge, dy: edge, turns: 0);
  if (index == 1) {
    return (
      dx: edge - geom.shiftX,
      dy: edge - geom.shiftY,
      turns: -6 * math.pi / 180,
    );
  }
  return (
    dx: edge + geom.shiftX,
    dy: edge - geom.shiftY,
    turns: 5 * math.pi / 180,
  );
}

class _FanPrint extends StatelessWidget {
  const _FanPrint({
    required this.story,
    required this.index,
    required this.photos,
    required this.cache,
    required this.mat,
    required this.displayPx,
  });

  final Story story;
  final int index;
  final PhotosGateway Function() photos;
  final ThreadPhotoCache cache;
  final double mat;
  final int displayPx;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: albumParchment,
        border: Border.all(color: albumPillBorder),
      ),
      child: Padding(
        padding: EdgeInsets.all(mat),
        child: ThreadPhoto(
          photos: photos(),
          cache: cache,
          path: story.photoPaths[index],
          editVersion: threadPhotoVersion(story, index),
          displayPx: displayPx,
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
