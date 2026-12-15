import 'dart:math' as math;
import 'dart:ui' show PathMetric;

import 'package:flutter/foundation.dart' show listEquals, visibleForTesting;
import 'package:flutter/rendering.dart';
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
const threadSampleStep = 2.0;
const threadSlopeDelta = 0.001;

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

double _hermite(double t, double y0, double y1, double m0, double m1) {
  final t2 = t * t;
  final t3 = t2 * t;
  return (2 * t3 - 3 * t2 + 1) * y0 +
      (t3 - 2 * t2 + t) * m0 +
      (-2 * t3 + 3 * t2) * y1 +
      (t3 - t2) * m1;
}

class ThreadBandRepaint {
  var pitches = const <double>[];
  var rowIds = const <String>[];
  var keys = const <GlobalKey>[];
  var firstBeat = 0;
  var lastBeat = 0;
  var oldestBeat = 0;
  final _heights = <String, double>{};
  double Function(double at) map = (double at) => at;
  var originNominal = 0.0;
  var knotArcAlongPath = 0.0;

  void prepare({
    required List<double> pitches,
    required List<String> rowIds,
    required List<GlobalKey> keys,
    required int firstBeat,
    required int lastBeat,
    required int oldestBeat,
  }) {
    final idsChanged = !listEquals(rowIds, this.rowIds);
    final pitchesChanged = !listEquals(pitches, this.pitches);
    this.pitches = pitches;
    this.rowIds = rowIds;
    this.keys = keys;
    this.firstBeat = firstBeat;
    this.lastBeat = lastBeat;
    this.oldestBeat = oldestBeat;
    if (idsChanged) {
      _heights.removeWhere((id, _) => !rowIds.contains(id));
    }
    if (pitchesChanged) _heights.clear();
    originNominal = _nominalAt(oldestBeat) + _pitchAt(oldestBeat) / 2;
    if (idsChanged || pitchesChanged) _rebuildMap();
  }

  void touch() {}

  void syncHeightsFromLayout() {
    var changed = false;
    for (var i = 0; i < keys.length; i++) {
      final id = i < rowIds.length ? rowIds[i] : null;
      if (id == null) continue;
      final live = _readRowHeight(keys[i]);
      if (live == null) continue;
      final prev = _heights[id];
      if (prev == null || (prev - live).abs() > 0.5) {
        _heights[id] = live;
        changed = true;
      }
    }
    if (!changed) return;
    _rebuildMap();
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

  double nominalAt(int rowIndex) => _nominalAt(rowIndex);

  double _nominalAt(int rowIndex) {
    var start = 0.0;
    for (var i = 0; i < rowIndex && i < pitches.length; i++) {
      start += pitches[i];
    }
    return start;
  }

  double _pitchAt(int index) {
    if (index < 0 || index >= pitches.length) return 0;
    return pitches[index];
  }

  void _rebuildMap() {
    if (pitches.isEmpty) {
      map = (double at) => at;
      return;
    }
    final nominal = List<double>.filled(pitches.length + 1, 0);
    final live = List<double>.filled(pitches.length + 1, 0);
    for (var i = 0; i < pitches.length; i++) {
      nominal[i + 1] = nominal[i] + pitches[i];
      live[i + 1] = live[i] + heightAt(i);
    }
    map = threadAxisMap(nominal, live);
  }

  double? _readRowHeight(GlobalKey key) {
    final context = key.currentContext;
    if (context is! Element || !context.mounted) return null;
    final box = context.renderObject;
    if (box is! RenderBox || !box.attached || !box.hasSize) return null;
    if (box.size.height <= 0) return null;
    return box.size.height;
  }
}

class ThreadBandPaintData {
  const ThreadBandPaintData({
    required this.repaint,
    required this.scroll,
    required this.singleSide,
    required this.spineCenterX,
    required this.stackKey,
  });

  final ThreadBandRepaint repaint;
  final ScrollController scroll;
  final bool singleSide;
  final double spineCenterX;
  final GlobalKey stackKey;
}

class ThreadSceneBandPainter extends CustomPainter {
  ThreadSceneBandPainter(this.data) : super(repaint: data.scroll);

  @visibleForTesting
  static void Function(Paint paint)? debugOnBandStroke;

  @visibleForTesting
  static void Function(Paint paint)? debugOnSpineStroke;

  final ThreadBandPaintData data;

  double get strokeWidth =>
      data.singleSide ? threadBandStrokeSingle : threadBandStroke;

  @override
  bool? hitTest(Offset position) => false;

  Path? debugCenterline(Size size) {
    final stackBox = data.stackKey.currentContext?.findRenderObject();
    if (stackBox is! RenderBox || size.isEmpty) return null;
    data.repaint.syncHeightsFromLayout();
    return _centerline(stackBox, size);
  }

  @visibleForTesting
  double? debugSeamTurnDegrees(Size size, double nominalAt) {
    final stackBox = data.stackKey.currentContext?.findRenderObject();
    if (stackBox is! RenderBox || size.isEmpty) return null;
    data.repaint.syncHeightsFromLayout();
    const delta = threadSlopeDelta;
    final repaint = data.repaint;
    int? anchorRow;
    for (var row = repaint.firstBeat; row <= repaint.lastBeat; row++) {
      if (_rowTop(stackBox, row) != null) {
        anchorRow = row;
        break;
      }
    }
    if (anchorRow == null) return null;
    final top = _rowTop(stackBox, anchorRow)!;
    final sAnchor = repaint.map(repaint.nominalAt(anchorRow));

    Offset point(double nom) {
      final wave = threadWaveOffset(
        nom - data.repaint.originNominal,
        singleSide: data.singleSide,
      );
      final y = top + repaint.map(nom) - sAnchor;
      return Offset(data.spineCenterX + wave, y);
    }

    final before = point(nominalAt - delta);
    final at = point(nominalAt);
    final after = point(nominalAt + delta);
    final left = math.atan2(at.dy - before.dy, at.dx - before.dx);
    final right = math.atan2(after.dy - at.dy, after.dx - at.dx);
    var turn = ((right - left).abs()) * 180 / math.pi;
    if (turn > 180) turn = 360 - turn;
    return turn;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final stackBox = data.stackKey.currentContext?.findRenderObject();
    if (stackBox is! RenderBox || size.isEmpty) return;

    data.repaint.syncHeightsFromLayout();

    final path = _centerline(stackBox, size);
    if (path == null) return;

    final bandPaint = Paint()
      ..color = sageTint
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    debugOnBandStroke?.call(bandPaint);
    canvas.drawPath(path, bandPaint);
    final spinePaint = _spinePaint();
    debugOnSpineStroke?.call(spinePaint);
    canvas.drawPath(
      _dashedSpine(path, data.repaint.knotArcAlongPath),
      spinePaint,
    );

    final knot = _knotOnPath(path, data.repaint);
    if (knot != null) {
      canvas.drawCircle(
        knot,
        threadKnotDiameter / 2,
        Paint()..color = albumTerracotta,
      );
    }
  }

  Paint _spinePaint() {
    return Paint()
      ..color = albumTerracotta
      ..style = PaintingStyle.stroke
      ..strokeWidth = threadSpineWidth
      ..strokeCap = StrokeCap.butt;
  }

  Path? _centerline(RenderBox stackBox, Size size) {
    final repaint = data.repaint;
    if (repaint.pitches.isEmpty) return null;

    final first = repaint.firstBeat;
    final last = repaint.lastBeat;
    if (last < first) return null;

    final built = <int>[];
    for (var i = first; i <= last; i++) {
      if (_rowTop(stackBox, i) != null) built.add(i);
    }
    if (built.isEmpty) return null;

    var start = built.first;
    var end = built.last;
    final visible = <int>[];
    for (final i in built) {
      final top = _rowTop(stackBox, i)!;
      final bottom = top + _rowLayoutHeight(stackBox, i);
      if (bottom >= 0 && top <= size.height) visible.add(i);
    }
    if (visible.isNotEmpty) {
      final firstVis = visible.first;
      final lastVis = visible.last;
      final startIdx = math.max(0, built.indexOf(firstVis) - 1);
      final endIdx = math.min(built.length - 1, built.indexOf(lastVis) + 1);
      start = built[startIdx];
      end = built[endIdx];
    }

    final yAnchor = _rowTop(stackBox, start);
    if (yAnchor == null) return null;
    final nomStart = repaint.nominalAt(start);
    final nomEnd = repaint.nominalAt(end) + repaint.pitches[end];
    final sAnchor = repaint.map(nomStart);
    final sEnd = repaint.map(nomEnd);
    final steps = math.max(1, ((sEnd - sAnchor) / threadSampleStep).ceil());
    final nominals = <double>{nomStart, nomEnd};
    for (var row = start; row <= end; row++) {
      nominals.add(repaint.nominalAt(row));
    }
    for (var i = 0; i <= steps; i++) {
      nominals.add(nomStart + (nomEnd - nomStart) * i / steps);
    }
    final samples = nominals.toList()..sort();

    final path = Path();
    var priorNom = double.nan;
    var started = false;
    for (final nom in samples) {
      if (nom == priorNom) continue;
      priorNom = nom;
      final wave = threadWaveOffset(
        nom - repaint.originNominal,
        singleSide: data.singleSide,
      );
      final y = yAnchor + repaint.map(nom) - sAnchor;
      final point = Offset(data.spineCenterX + wave, y);
      if (!started) {
        path.moveTo(point.dx, point.dy);
        started = true;
      } else {
        path.lineTo(point.dx, point.dy);
      }
    }
    if (!started) return null;
    data.repaint.knotArcAlongPath = _knotArc(path, stackBox, repaint);
    return path;
  }

  double _knotArc(Path path, RenderBox stackBox, ThreadBandRepaint repaint) {
    final top = _rowTop(stackBox, repaint.oldestBeat);
    if (top == null) return 0;
    final knotY = top + threadKnotDrop;
    final oldestPitch = repaint.pitches[repaint.oldestBeat];
    final rowH = repaint.heightAt(repaint.oldestBeat);
    final knotNominal =
        repaint.nominalAt(repaint.oldestBeat) +
        oldestPitch * (rowH == 0 ? 0 : threadKnotDrop / rowH);
    final knotX =
        data.spineCenterX +
        threadWaveOffset(
          knotNominal - repaint.originNominal,
          singleSide: data.singleSide,
        );
    return _arcNearest(path, Offset(knotX, knotY));
  }

  Offset? _knotOnPath(Path path, ThreadBandRepaint repaint) {
    final arc = data.repaint.knotArcAlongPath;
    if (arc <= 0) return null;
    final metric = path.computeMetrics().first;
    return metric.getTangentForOffset(arc)?.position;
  }

  double _arcNearest(Path path, Offset point) {
    var best = 0.0;
    var nearest = double.infinity;
    for (final metric in path.computeMetrics()) {
      final last = metric.length;
      for (var d = 0.0; d <= last; d += 0.5) {
        final tangent = metric.getTangentForOffset(math.min(d, last));
        if (tangent == null) continue;
        final gap = (tangent.position - point).distance;
        if (gap >= nearest) continue;
        nearest = gap;
        best = d;
      }
    }
    return best;
  }

  double? _rowTop(RenderBox stackBox, int index) {
    if (index < 0 || index >= data.repaint.keys.length) return null;
    final context = data.repaint.keys[index].currentContext;
    if (context is! Element || !context.mounted) return null;
    final box = context.renderObject;
    if (box is! RenderBox || !box.attached || !box.hasSize) return null;
    return box.localToGlobal(Offset.zero, ancestor: stackBox).dy;
  }

  double _rowLayoutHeight(RenderBox stackBox, int index) {
    final context = data.repaint.keys[index].currentContext;
    if (context is Element && context.mounted) {
      final box = context.renderObject;
      if (box is RenderBox && box.hasSize) return box.size.height;
    }
    return data.repaint.heightAt(index);
  }

  Path _dashedSpine(Path line, double knotArc) {
    final dashed = Path();
    const period = threadDashUnit;
    final dash = period / 2;
    for (final metric in line.computeMetrics()) {
      final length = metric.length;
      if (length <= 0) continue;
      var offset = knotArc % period;
      if (offset < 0) offset += period;
      while (offset < length) {
        final end = math.min(offset + dash, length);
        if (end > offset) {
          dashed.addPath(metric.extractPath(offset, end), Offset.zero);
        }
        offset += period;
      }
    }
    return dashed;
  }

  @override
  bool shouldRepaint(ThreadSceneBandPainter old) {
    return data.spineCenterX != old.data.spineCenterX ||
        data.singleSide != old.data.singleSide ||
        !identical(data.repaint, old.data.repaint);
  }
}
