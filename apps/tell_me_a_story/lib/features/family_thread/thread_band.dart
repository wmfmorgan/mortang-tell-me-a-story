import 'dart:math' as math;
import 'dart:ui' show PathMetric;

import 'package:flutter/foundation.dart' show listEquals;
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
const threadDashUnit = 10.0;
const threadDashHalf = 5.0;
const threadSampleStep = 2.0;
const threadAxisBisectSteps = 16;
const threadSlopeDelta = 0.001;
const threadBleedEpsilon = 1e-6;
const threadArcSearchStep = 0.5;

double threadPathArcNearest(PathMetric metric, Offset point) {
  var best = 0.0;
  var nearest = double.infinity;
  final last = math.max(0.0, metric.length);
  for (var distance = 0.0; distance <= last; distance += threadArcSearchStep) {
    final tangent = metric.getTangentForOffset(math.min(distance, last));
    if (tangent == null) continue;
    final gap = (tangent.position - point).distance;
    if (gap >= nearest) continue;
    nearest = gap;
    best = distance;
  }
  return best;
}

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

class ThreadBandRepaint extends ChangeNotifier {
  var pitches = const <double>[];
  var rowIds = const <String>[];
  var keys = const <GlobalKey>[];
  final _heights = <String, double>{};
  double Function(double at) map = (double at) => at;
  var mapGeneration = 0;

  void prepare({
    required List<double> pitches,
    required List<String> rowIds,
    required List<GlobalKey> keys,
  }) {
    final idsChanged = !listEquals(rowIds, this.rowIds);
    final pitchesChanged = !listEquals(pitches, this.pitches);
    this.pitches = pitches;
    this.rowIds = rowIds;
    this.keys = keys;
    if (idsChanged) {
      _heights.removeWhere((id, _) => !rowIds.contains(id));
    }
    if (pitchesChanged) _heights.clear();
    if (idsChanged || pitchesChanged) _rebuildMap();
  }

  void syncFromLayout() {
    var changed = false;
    for (var i = 0; i < keys.length; i++) {
      final id = i < rowIds.length ? rowIds[i] : null;
      if (id == null) continue;
      final live = _readHeight(keys[i]);
      if (live == null) continue;
      final prev = _heights[id];
      if (prev == null || (prev - live).abs() > 0.5) {
        _heights[id] = live;
        changed = true;
      }
    }
    if (!changed) return;
    _rebuildMap();
    notifyListeners();
  }

  double heightAt(int index) {
    if (index < 0 || index >= pitches.length) return 0;
    final id = index < rowIds.length ? rowIds[index] : null;
    if (id != null) {
      final live = _heights[id];
      if (live != null && live > 0) return live;
    }
    return pitches[index];
  }

  double rowY(int rowIndex, double t, double pitch) {
    final start = nominalStart(rowIndex);
    return map(start + pitch * t) - map(start);
  }

  double nominalStart(int rowIndex) {
    var start = 0.0;
    for (var i = 0; i < rowIndex && i < pitches.length; i++) {
      start += pitches[i];
    }
    return start;
  }

  void _rebuildMap() {
    if (pitches.isEmpty) {
      map = (double at) => at;
      mapGeneration++;
      return;
    }
    final nominal = List<double>.filled(pitches.length + 1, 0);
    final live = List<double>.filled(pitches.length + 1, 0);
    for (var i = 0; i < pitches.length; i++) {
      nominal[i + 1] = nominal[i] + pitches[i];
      live[i + 1] = live[i] + heightAt(i);
    }
    map = threadAxisMap(nominal, live);
    mapGeneration++;
  }

  double? _readHeight(GlobalKey key) {
    final context = key.currentContext;
    if (context is! Element || !context.mounted) return null;
    final box = context.renderObject;
    if (box is! RenderBox || !box.attached || !box.hasSize) return null;
    if (box.size.height <= 0) return null;
    return box.size.height;
  }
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
    required this.row,
    required this.heights,
  });

  final double laneWidth;
  final bool singleSide;
  final double axisTop;
  final double axisBottom;
  final bool roundStart;
  final bool roundEnd;
  final bool knot;
  final bool draws;
  final int row;
  final ThreadBandRepaint heights;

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
  ThreadBandPainter(this.band) : super(repaint: band.heights);

  final ThreadBand band;

  double get strokeWidth =>
      band.singleSide ? threadBandStrokeSingle : threadBandStroke;

  Paint get bandPaint => _bandStrokePaint(rounded: false);

  Paint _bandStrokePaint({required bool rounded}) {
    return Paint()
      ..color = sageTint
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = rounded ? StrokeCap.round : StrokeCap.butt;
  }

  Paint _stroke(Color color, double width) {
    return Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.butt;
  }

  Paint get spinePaint => _stroke(albumTerracotta, threadSpineWidth);

  double xAt(double pixel, double height) {
    return _atLiveY(pixel, height).dx;
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (!band.draws || size.isEmpty) return;
    final rounded = band.roundStart || band.roundEnd;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.drawPath(
      _body(size, bleed: true),
      _bandStrokePaint(rounded: rounded),
    );
    canvas.drawPath(dashedSpine(size), spinePaint);
    canvas.restore();
    final knotAt = knotCenter(size);
    if (knotAt == null) return;
    canvas.drawCircle(
      knotAt,
      threadKnotDiameter / 2,
      Paint()..color = albumTerracotta,
    );
  }

  Path centerline(Size size) => _body(size, bleed: false);

  Path dashedSpine(Size size) => _dashes(centerline(size), size);

  List<Offset> capCenters(Size size) {
    if (!band.draws || size.isEmpty) return const [];
    final radius = strokeWidth / 2;
    return [
      if (band.roundStart) _atLiveY(-radius, size.height),
      if (band.roundEnd) _atLiveY(size.height + radius, size.height),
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
        next.roundStart != prev.roundStart ||
        next.roundEnd != prev.roundEnd ||
        next.knot != prev.knot ||
        next.draws != prev.draws ||
        next.row != prev.row ||
        next.heights.mapGeneration != prev.heights.mapGeneration;
  }

  Path _body(Size size, {required bool bleed}) {
    final pitch = band.axisBottom - band.axisTop;
    final heights = band.heights;
    final before = bleed ? _bleed(0, pitch) : 0.0;
    final after = bleed ? _bleed(1, pitch) : 0.0;
    final span = 1 + before + after;
    final steps = math.max(1, (span * size.height / threadSampleStep).ceil());
    final path = Path();
    for (var i = 0; i <= steps; i++) {
      final t = -before + span * i / steps;
      final point = Offset(
        _xForNominal(band.axisTop + pitch * t),
        heights.rowY(band.row, t, pitch),
      );
      if (i == 0) {
        path.moveTo(point.dx, point.dy);
      } else {
        path.lineTo(point.dx, point.dy);
      }
    }
    return path;
  }

  Offset _atLiveY(double y, double height) {
    final pitch = band.axisBottom - band.axisTop;
    return Offset(_xForNominal(_nominalForLive(y, pitch)), y);
  }

  double _xForNominal(double nominal) {
    return band.laneWidth / 2 +
        threadWaveOffset(nominal, singleSide: band.singleSide);
  }

  double _nominalForLive(double y, double pitch) {
    final heights = band.heights;
    final endY = heights.rowY(band.row, 1, pitch);
    if (y <= 0 || y >= endY) {
      final atEnd = y >= endY;
      final slope = _slope(atEnd ? 1 : 0, pitch);
      final safe = slope == 0 ? 1.0 : slope;
      final origin = atEnd ? band.axisBottom : band.axisTop;
      return origin + (y - (atEnd ? endY : 0)) / safe;
    }
    var low = 0.0;
    var high = 1.0;
    for (var step = 0; step < threadAxisBisectSteps; step++) {
      final mid = (low + high) / 2;
      final below = heights.rowY(band.row, mid, pitch) < y;
      low = below ? mid : low;
      high = below ? high : mid;
    }
    return band.axisTop + pitch * (low + high) / 2;
  }

  double _slope(double t, double pitch) {
    final span = 2 * threadSlopeDelta * pitch;
    if (span == 0) return 1;
    final heights = band.heights;
    final dy =
        heights.rowY(band.row, t + threadSlopeDelta, pitch) -
        heights.rowY(band.row, t - threadSlopeDelta, pitch);
    return dy / span;
  }

  double _bleed(double t, double pitch) {
    final rise = _slope(t, pitch).abs() * pitch;
    return strokeWidth / (rise < threadBleedEpsilon ? 1 : rise);
  }

  Path _dashes(Path line, Size size) {
    final dashed = Path();
    for (final metric in line.computeMetrics()) {
      final arc = metric.length;
      if (arc <= 0) continue;
      final anchor = band.knot ? _knotArc(metric, size) : 0.0;
      final covered = arc - anchor;
      if (covered <= 0) continue;
      final count = math.max(1, (covered / threadDashUnit).round());
      final period = covered / count;
      final dash = math.min(threadDashHalf, period / 2);
      dashed.addPath(metric.extractPath(anchor, anchor + dash), Offset.zero);
      for (var i = 1; i < count; i++) {
        final from = anchor + i * period;
        dashed.addPath(
          metric.extractPath(from, from + period / 2),
          Offset.zero,
        );
      }
    }
    return dashed;
  }

  double _knotArc(PathMetric metric, Size size) {
    final knot = knotCenter(size);
    if (knot == null) return 0;
    return threadPathArcNearest(metric, knot);
  }
}
