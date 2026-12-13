import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../core/theme/album_theme.dart';

const threadPitchLandmark = 56.0;
const threadPitchNonMatching = 44.0;
const threadPitchOverview = 104.0;
const threadPitchBrowse = 96.0;
const threadPitchRead = 320.0;

const threadWaveAmplitude = 24.0;
const threadWaveLength = 360.0;
const threadWaveAmplitudeSingle = 6.0;
const threadWaveLengthSingle = 280.0;
const threadBandStroke = 28.0;
const threadBandStrokeSingle = 16.0;
const threadBandLaneSingle = 28.0;
const threadSpineWidth = 2.0;
const threadKnotDiameter = 8.0;
const threadKnotDrop = 8.0;
const threadBandEnd = 24.0;
const threadSliceBleed = 2.0;
const threadDashUnit = 10.0;

double threadWaveOffset(double y, {required bool singleSide}) {
  final amplitude = singleSide
      ? threadWaveAmplitudeSingle
      : threadWaveAmplitude;
  final length = singleSide ? threadWaveLengthSingle : threadWaveLength;
  return amplitude * math.sin(2 * math.pi * y / length);
}

List<({double top, double bottom})> threadBandSlices(
  List<double> pitches,
  int firstBeat,
) {
  final tops = List<double>.filled(pitches.length, 0);
  var cursor = 0.0;
  for (var i = 0; i < pitches.length; i++) {
    tops[i] = cursor;
    cursor += pitches[i];
  }
  final origin = tops[firstBeat] + pitches[firstBeat] / 2;
  return [
    for (var i = 0; i < pitches.length; i++)
      (top: tops[i] - origin, bottom: tops[i] + pitches[i] - origin),
  ];
}

class ThreadBand extends StatelessWidget {
  const ThreadBand({
    super.key,
    required this.laneWidth,
    required this.singleSide,
    required this.axisTop,
    required this.axisBottom,
    required this.roundStart,
    required this.roundEnd,
    required this.knot,
    required this.draws,
  });

  final double laneWidth;
  final bool singleSide;
  final double axisTop;
  final double axisBottom;
  final bool roundStart;
  final bool roundEnd;
  final bool knot;
  final bool draws;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: RepaintBoundary(
        child: ClipRect(
          child: CustomPaint(
            painter: ThreadBandPainter(this),
            child: SizedBox(width: laneWidth),
          ),
        ),
      ),
    );
  }
}

class ThreadBandPainter extends CustomPainter {
  ThreadBandPainter(this.band);

  final ThreadBand band;

  double get laneWidth => band.laneWidth;
  bool get singleSide => band.singleSide;
  double get axisTop => band.axisTop;
  double get axisBottom => band.axisBottom;
  bool get roundStart => band.roundStart;
  bool get roundEnd => band.roundEnd;
  bool get knot => band.knot;
  bool get draws => band.draws;

  double get strokeWidth =>
      singleSide ? threadBandStrokeSingle : threadBandStroke;

  Paint _stroke(Color color, double width) {
    return Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.butt;
  }

  Paint get bandPaint => _stroke(sageTint, strokeWidth);

  Paint get spinePaint => _stroke(albumTerracotta, threadSpineWidth);

  double nominalAt(double pixel, double height) {
    final span = axisBottom - axisTop;
    if (height == 0) return axisTop;
    return axisTop + (pixel / height) * span;
  }

  double xAt(double pixel, double height) {
    return laneWidth / 2 +
        threadWaveOffset(nominalAt(pixel, height), singleSide: singleSide);
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (!draws || size.isEmpty) return;
    canvas.drawPath(centerline(size), bandPaint);
    for (final cap in capCenters(size)) {
      canvas.drawCircle(cap, strokeWidth / 2, Paint()..color = sageTint);
    }
    canvas.drawPath(dashedSpine(size), spinePaint);
    final knotAt = knotCenter(size);
    if (knotAt == null) return;
    canvas.drawCircle(
      knotAt,
      knotDiameter / 2,
      Paint()..color = albumTerracotta,
    );
  }

  double get knotDiameter => threadKnotDiameter;

  Path centerline(Size size) {
    final extent = _strokeExtent(size.height);
    return _pathThrough(size, extent.start, extent.end);
  }

  Path spineLine(Size size) {
    final extent = _dashExtent(size.height);
    if (extent.end <= extent.start) return Path();
    return _pathThrough(size, extent.start, extent.end);
  }

  Path dashedSpine(Size size) => _dashes(spineLine(size));

  List<Offset> capCenters(Size size) {
    if (!draws || size.isEmpty) return const [];
    final extent = _strokeExtent(size.height);
    return [
      if (roundStart) Offset(xAt(extent.start, size.height), extent.start),
      if (roundEnd) Offset(xAt(extent.end, size.height), extent.end),
    ];
  }

  Offset? knotCenter(Size size) {
    if (!knot || !draws || size.isEmpty) return null;
    final y = size.height / 2 - threadBandEnd + threadKnotDrop;
    return Offset(xAt(y, size.height), y);
  }

  @override
  bool shouldRepaint(ThreadBandPainter old) {
    return laneWidth != old.laneWidth ||
        singleSide != old.singleSide ||
        axisTop != old.axisTop ||
        axisBottom != old.axisBottom ||
        roundStart != old.roundStart ||
        roundEnd != old.roundEnd ||
        knot != old.knot ||
        draws != old.draws;
  }

  ({double start, double end}) _strokeExtent(double height) {
    final centre = height / 2;
    final start = roundStart ? centre - threadBandEnd : -threadSliceBleed;
    final end = roundEnd ? centre + threadBandEnd : height + threadSliceBleed;
    return (start: start, end: end);
  }

  ({double start, double end}) _dashExtent(double height) {
    final stroke = _strokeExtent(height);
    final start = math.max(0.0, stroke.start);
    final end = math.min(height, stroke.end);
    if (end < start) return (start: start, end: start);
    return (start: start, end: end);
  }

  Path _pathThrough(Size size, double start, double end) {
    final pixels = _pixels(start, end, size.height);
    final path = Path();
    for (var i = 0; i < pixels.length; i++) {
      final x = xAt(pixels[i], size.height);
      if (i == 0) {
        path.moveTo(x, pixels[i]);
      } else {
        path.lineTo(x, pixels[i]);
      }
    }
    return path;
  }

  List<double> _pixels(double start, double end, double height) {
    final steps = math.max(1, ((end - start) / 2).ceil());
    final raw = <double>[
      for (var i = 0; i <= steps; i++) start + (end - start) * i / steps,
      if (start < 0 && end > 0) 0,
      if (start < height && end > height) height,
    ]..sort();
    final pixels = <double>[];
    for (final value in raw) {
      if (pixels.isEmpty || value - pixels.last > 0.01) pixels.add(value);
    }
    return pixels;
  }

  Path _dashes(Path line) {
    final dashed = Path();
    for (final metric in line.computeMetrics()) {
      final arc = metric.length;
      if (arc <= 0) continue;
      final count = math.max(1, (arc / threadDashUnit).round());
      final period = arc / count;
      final dash = period / 2;
      for (var i = 0; i < count; i++) {
        final from = i * period;
        dashed.addPath(metric.extractPath(from, from + dash), Offset.zero);
      }
    }
    return dashed;
  }
}
