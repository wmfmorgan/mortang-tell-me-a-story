import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../core/theme/album_theme.dart';

// Nominal axis pitches. Deliberately not the laid-out extents.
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
const threadDashUnit = 10.0;

double Function(double at) threadAxisMap(
  List<double> nominal,
  List<double> live,
) {
  final slope = threadAxisTangents(nominal, live);
  return (double at) {
    var index = 0;
    while (index < nominal.length - 2 && at > nominal[index + 1]) {
      index++;
    }
    final span = nominal[index + 1] - nominal[index];
    final t = span == 0 ? 0.0 : (at - nominal[index]) / span;
    return _hermite(
      t,
      live[index],
      live[index + 1],
      slope[index] * span,
      slope[index + 1] * span,
    );
  };
}

List<double> threadAxisTangents(List<double> nominal, List<double> live) {
  final count = nominal.length - 1;
  if (count <= 0) return const [1];
  final secant = List<double>.generate(count, (index) {
    final span = nominal[index + 1] - nominal[index];
    if (span == 0) return 1.0;
    return (live[index + 1] - live[index]) / span;
  });
  return List<double>.generate(nominal.length, (knot) {
    if (knot == 0) return secant.first;
    if (knot == count) return secant.last;
    final left = secant[knot - 1];
    final right = secant[knot];
    if (left == 0 || right == 0 || left.sign != right.sign) return 0.0;
    return 2 * left * right / (left + right);
  });
}

double threadWaveOffset(double y, {required bool singleSide}) {
  final amplitude = singleSide
      ? threadWaveAmplitudeSingle
      : threadWaveAmplitude;
  final length = singleSide ? threadWaveLengthSingle : threadWaveLength;
  return amplitude * math.sin(2 * math.pi * y / length);
}

List<({double top, double bottom})> threadBandSlices(
  List<double> pitches,
  int originBeat,
) {
  final tops = List<double>.filled(pitches.length, 0);
  var cursor = 0.0;
  for (var i = 0; i < pitches.length; i++) {
    tops[i] = cursor;
    cursor += pitches[i];
  }
  final origin = tops[originBeat] + pitches[originBeat] / 2;
  return [
    for (var i = 0; i < pitches.length; i++)
      (top: tops[i] - origin, bottom: tops[i] + pitches[i] - origin),
  ];
}

double _hermite(double t, double y0, double y1, double m0, double m1) {
  final t2 = t * t;
  final t3 = t2 * t;
  return (2 * t3 - 3 * t2 + 1) * y0 +
      (t3 - 2 * t2 + t) * m0 +
      (-2 * t3 + 3 * t2) * y1 +
      (t3 - t2) * m1;
}

class ThreadBand extends StatelessWidget {
  const ThreadBand({
    super.key,
    required this.laneWidth,
    required this.singleSide,
    required this.axisTop,
    required this.axisBottom,
    required this.tangentStart,
    required this.tangentEnd,
    required this.roundStart,
    required this.roundEnd,
    required this.knot,
    required this.draws,
  });

  final double laneWidth;
  final bool singleSide;
  final double axisTop;
  final double axisBottom;
  final double tangentStart;
  final double tangentEnd;
  final bool roundStart;
  final bool roundEnd;
  final bool knot;
  final bool draws;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: RepaintBoundary(
        child: CustomPaint(
          painter: ThreadBandPainter(this),
          child: SizedBox(width: laneWidth),
        ),
      ),
    );
  }
}

class ThreadBandPainter extends CustomPainter {
  ThreadBandPainter(this.band);

  final ThreadBand band;

  double get strokeWidth =>
      band.singleSide ? threadBandStrokeSingle : threadBandStroke;

  Paint _stroke(Color color, double width) {
    return Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.butt;
  }

  Paint get bandPaint => _stroke(sageTint, strokeWidth);

  Paint get spinePaint => _stroke(albumTerracotta, threadSpineWidth);

  double xAt(double pixel, double height) {
    return _atLiveY(pixel, height).dx;
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (!band.draws || size.isEmpty) return;
    final body = centerline(size);
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.drawPath(body, bandPaint);
    canvas.drawPath(dashedSpine(size), spinePaint);
    canvas.restore();
    _drawCaps(canvas, size);
    final knotAt = knotCenter(size);
    if (knotAt == null) return;
    canvas.drawCircle(
      knotAt,
      threadKnotDiameter / 2,
      Paint()..color = albumTerracotta,
    );
  }

  Path centerline(Size size) => _body(size);

  Path dashedSpine(Size size) => _dashes(centerline(size));

  List<Offset> capCenters(Size size) {
    if (!band.draws || size.isEmpty) return const [];
    final centre = size.height / 2;
    return [
      if (band.roundStart) _atLiveY(centre - threadBandEnd, size.height),
      if (band.roundEnd) _atLiveY(centre + threadBandEnd, size.height),
    ];
  }

  Offset? knotCenter(Size size) {
    if (!band.knot || !band.draws || size.isEmpty) return null;
    return _atLiveY(threadKnotDrop, size.height);
  }

  @override
  bool shouldRepaint(ThreadBandPainter old) {
    final next = band;
    final prev = old.band;
    return next.laneWidth != prev.laneWidth ||
        next.singleSide != prev.singleSide ||
        next.axisTop != prev.axisTop ||
        next.axisBottom != prev.axisBottom ||
        next.tangentStart != prev.tangentStart ||
        next.tangentEnd != prev.tangentEnd ||
        next.roundStart != prev.roundStart ||
        next.roundEnd != prev.roundEnd ||
        next.knot != prev.knot ||
        next.draws != prev.draws;
  }

  void _drawCaps(Canvas canvas, Size size) {
    final fill = Paint()..color = sageTint;
    for (final cap in capCenters(size)) {
      canvas.drawCircle(cap, strokeWidth / 2, fill);
    }
  }

  Path _body(Size size) {
    final pitch = band.axisBottom - band.axisTop;
    final steps = math.max(1, (size.height / 2).ceil());
    final path = Path();
    for (var i = 0; i <= steps; i++) {
      final t = i / steps;
      final y = _rowY(t, size.height, pitch);
      final x = _xForNominal(band.axisTop + pitch * t);
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    return path;
  }

  double _rowY(double t, double height, double pitch) {
    return _hermite(
      t,
      0,
      height,
      band.tangentStart * pitch,
      band.tangentEnd * pitch,
    );
  }

  Offset _atLiveY(double y, double height) {
    final pitch = band.axisBottom - band.axisTop;
    final nominal = _nominalForLive(y, height, pitch);
    return Offset(_xForNominal(nominal), y);
  }

  double _xForNominal(double nominal) {
    return band.laneWidth / 2 +
        threadWaveOffset(nominal, singleSide: band.singleSide);
  }

  double _nominalForLive(double y, double height, double pitch) {
    if (y <= 0 || y >= height) {
      final atEnd = y >= height;
      final slope = atEnd ? band.tangentEnd : band.tangentStart;
      final safe = slope == 0 ? 1.0 : slope;
      final origin = atEnd ? band.axisBottom : band.axisTop;
      final base = atEnd ? height : 0.0;
      return origin + (y - base) / safe;
    }
    var low = 0.0;
    var high = 1.0;
    for (var step = 0; step < 16; step++) {
      final mid = (low + high) / 2;
      final below = _rowY(mid, height, pitch) < y;
      low = below ? mid : low;
      high = below ? high : mid;
    }
    return band.axisTop + pitch * (low + high) / 2;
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
