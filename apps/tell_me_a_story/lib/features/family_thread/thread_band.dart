import 'dart:math' as math;
import 'dart:ui' show PathMetric;

import 'package:flutter/foundation.dart'
    show ChangeNotifier, listEquals, visibleForTesting;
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
const threadSampleStep = 1.0;
const threadSlopeDelta = 0.001;
const threadArcSearchStep = 0.5;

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

/// Spine x at a live y inside [rowIndex], using B1's map and wave.
double threadSpineXAt({
  required ThreadBandRepaint repaint,
  required int rowIndex,
  required double liveYInRow,
  required double spineCenterX,
  required bool singleSide,
}) {
  if (repaint.pitches.isEmpty) return spineCenterX;
  if (rowIndex < 0 || rowIndex >= repaint.pitches.length) {
    return spineCenterX;
  }
  repaint.syncHeightsFromLayoutIfDirty();
  var live = liveYInRow;
  for (var i = 0; i < rowIndex; i++) {
    live += repaint.heightAt(i);
  }
  final nominal = _nominalAtLive(repaint, live);
  return spineCenterX +
      threadWaveOffset(nominal - repaint.originNominal, singleSide: singleSide);
}

double _nominalAtLive(ThreadBandRepaint repaint, double live) {
  final last = repaint.pitches.length - 1;
  if (last < 0) return 0;
  final nomEnd = repaint.nominalAt(last) + repaint.pitches[last];
  var lo = 0.0;
  var hi = nomEnd;
  for (var i = 0; i < 32; i++) {
    final mid = (lo + hi) / 2;
    if (repaint.map(mid) < live) {
      lo = mid;
    } else {
      hi = mid;
    }
  }
  return (lo + hi) / 2;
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
  List<double> _pitches = const [];
  List<double> _nominalStarts = const [0];
  List<String> _rowIds = const [];
  List<GlobalKey> _keys = const [];
  int _firstBeat = 0;
  int _lastBeat = 0;
  int _oldestBeat = 0;
  final _heights = <String, double>{};
  double Function(double at) _map = (double at) => at;
  double _originNominal = 0.0;
  var _heightsDirty = false;
  var _notifyScheduled = false;

  List<double> get pitches => _pitches;
  List<GlobalKey> get keys => _keys;
  int get firstBeat => _firstBeat;
  int get lastBeat => _lastBeat;
  int get oldestBeat => _oldestBeat;
  double Function(double at) get map => _map;
  double get originNominal => _originNominal;

  void prepare({
    required List<double> pitches,
    required List<String> rowIds,
    required List<GlobalKey> keys,
    required int firstBeat,
    required int lastBeat,
    required int oldestBeat,
  }) {
    final idsChanged = !listEquals(rowIds, _rowIds);
    final pitchesChanged = !listEquals(pitches, _pitches);
    _pitches = pitches;
    _rowIds = rowIds;
    _keys = keys;
    _firstBeat = firstBeat;
    _lastBeat = lastBeat;
    _oldestBeat = oldestBeat;
    if (idsChanged) {
      _heights.removeWhere((id, _) => !rowIds.contains(id));
    }
    if (pitchesChanged) _heights.clear();
    _rebuildMap();
  }

  void touch() {
    _heightsDirty = true;
    _scheduleMarkerSync();
  }

  void _scheduleMarkerSync() {
    if (_notifyScheduled) return;
    _notifyScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _notifyScheduled = false;
      if (_heightsDirty) syncHeightsFromLayoutIfDirty();
      notifyListeners();
    });
  }

  void syncHeightsFromLayoutIfDirty() {
    _heightsDirty = false;
    _pullHeightsFromLayout();
  }

  void _pullHeightsFromLayout() {
    var changed = false;
    for (var i = 0; i < _keys.length; i++) {
      if (i >= _rowIds.length) break;
      final id = _rowIds[i];
      final live = _readRowHeight(_keys[i]);
      if (live == null) continue;
      final prev = _heights[id];
      if (prev == null || (prev - live).abs() > 0.5) {
        _heights[id] = live;
        changed = true;
      }
    }
    if (changed) _rebuildMap();
  }

  double heightAt(int index) {
    if (index < 0 || index >= _pitches.length) return 0;
    if (index < _rowIds.length) {
      final live = _heights[_rowIds[index]];
      if (live != null && live > 0) return live;
    }
    return _pitches[index];
  }

  double rowHeight(int index) {
    syncHeightsFromLayoutIfDirty();
    return heightAt(index);
  }

  double nominalAt(int rowIndex) {
    if (rowIndex < 0 || rowIndex >= _nominalStarts.length) return 0;
    return _nominalStarts[rowIndex];
  }

  void _rebuildMap() {
    if (_pitches.isEmpty) {
      _nominalStarts = const [0];
      _map = (double at) => at;
      _originNominal = 0;
      return;
    }
    final nominal = List<double>.filled(_pitches.length + 1, 0);
    final live = List<double>.filled(_pitches.length + 1, 0);
    for (var i = 0; i < _pitches.length; i++) {
      nominal[i + 1] = nominal[i] + _pitches[i];
      live[i + 1] = live[i] + heightAt(i);
    }
    _nominalStarts = nominal;
    _map = threadAxisMap(nominal, live);
    final oldest = _oldestBeat.clamp(0, _pitches.length - 1);
    _originNominal = nominal[oldest] + _pitches[oldest] / 2;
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
  ThreadSceneBandPainter(this.data)
    : super(repaint: Listenable.merge([data.scroll, data.repaint]));

  @visibleForTesting
  static void Function(Paint paint)? debugOnBandStroke;

  @visibleForTesting
  static void Function(Paint paint)? debugOnSpineStroke;

  @visibleForTesting
  static int debugPaintCount = 0;

  final ThreadBandPaintData data;

  double get strokeWidth =>
      data.singleSide ? threadBandStrokeSingle : threadBandStroke;

  @override
  bool? hitTest(Offset position) => false;

  Path? debugCenterline(Size size) {
    final stackBox = data.stackKey.currentContext?.findRenderObject();
    if (stackBox is! RenderBox || size.isEmpty) return null;
    return _centerline(stackBox, size)?.path;
  }

  /// Scene x on the painted spine at [sceneY], for widget tests.
  @visibleForTesting
  double? centerlineXAt(Size size, double sceneY) {
    final path = debugCenterline(size);
    if (path == null) return null;
    final metric = path.computeMetrics().first;
    final length = metric.length;
    if (length <= 0) return null;
    double yAt(double arc) => metric.getTangentForOffset(arc)!.position.dy;
    if (yAt(0) >= sceneY) return metric.getTangentForOffset(0)!.position.dx;
    if (yAt(length) <= sceneY) {
      return metric.getTangentForOffset(length)!.position.dx;
    }
    var lo = 0.0;
    var hi = length;
    for (var i = 0; i < 32; i++) {
      final mid = (lo + hi) / 2;
      if (yAt(mid) < sceneY) {
        lo = mid;
      } else {
        hi = mid;
      }
    }
    return metric.getTangentForOffset((lo + hi) / 2)!.position.dx;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final stackBox = data.stackKey.currentContext?.findRenderObject();
    if (stackBox is! RenderBox || size.isEmpty) return;

    data.repaint.syncHeightsFromLayoutIfDirty();

    final line = _centerline(stackBox, size);
    if (line == null) return;

    assert(() {
      debugPaintCount++;
      return true;
    }());
    final path = line.path;
    final bandPaint = Paint()
      ..color = sageTint
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    debugOnBandStroke?.call(bandPaint);
    canvas.drawPath(path, bandPaint);
    final spinePaint = _spinePaint();
    debugOnSpineStroke?.call(spinePaint);
    canvas.drawPath(_dashedSpine(path, line.knotArc), spinePaint);

    final knot = _knotOnPath(path, line.knotArc);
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

  ({Path path, double knotArc})? _centerline(RenderBox stackBox, Size size) {
    final repaint = data.repaint;
    if (repaint.pitches.isEmpty) return null;

    final first = repaint.firstBeat;
    final last = repaint.lastBeat;
    if (last < first) return null;

    var builtFirst = -1;
    var builtLast = -1;
    var visFirst = -1;
    var visLast = -1;
    for (var i = first; i <= last; i++) {
      final top = _rowTop(stackBox, i);
      if (top == null) continue;
      if (builtFirst < 0) builtFirst = i;
      builtLast = i;
      final bottom = top + repaint.rowHeight(i);
      if (bottom >= 0 && top <= size.height) {
        if (visFirst < 0) visFirst = i;
        visLast = i;
      }
    }
    if (builtFirst < 0) return null;

    var start = builtFirst;
    var end = builtLast;
    if (visFirst >= 0) {
      for (var i = visFirst - 1; i >= builtFirst; i--) {
        if (_rowTop(stackBox, i) != null) {
          start = i;
          break;
        }
      }
      for (var i = visLast + 1; i <= builtLast; i++) {
        if (_rowTop(stackBox, i) != null) {
          end = i;
          break;
        }
      }
    }

    final yAnchor = _rowTop(stackBox, start);
    if (yAnchor == null) return null;
    final nomStart = repaint.nominalAt(start);
    final nomEnd = repaint.nominalAt(end + 1);
    final sAnchor = repaint.map(nomStart);
    final sEnd = repaint.map(nomEnd);
    final steps = math.max(1, ((sEnd - sAnchor) / threadSampleStep).ceil());

    final path = Path();
    var priorNom = double.nan;
    var started = false;
    void addNom(double nom) {
      if (nom == priorNom) return;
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

    final samples = <double>{nomStart, nomEnd};
    for (var row = start + 1; row <= end; row++) {
      samples.add(repaint.nominalAt(row));
    }
    for (var i = 0; i <= steps; i++) {
      samples.add(nomStart + (nomEnd - nomStart) * i / steps);
    }
    for (final nom in (samples.toList()..sort())) {
      addNom(nom);
    }
    if (!started) return null;

    final knotArc = _knotArc(path, stackBox, repaint);
    return (path: path, knotArc: knotArc);
  }

  double _knotArc(Path path, RenderBox stackBox, ThreadBandRepaint repaint) {
    final top = _rowTop(stackBox, repaint.oldestBeat);
    if (top == null) return 0;
    final knotY = top + threadKnotDrop;
    final rowH = repaint.rowHeight(repaint.oldestBeat);
    final oldestPitch = repaint.pitches[repaint.oldestBeat];
    final knotNominal =
        repaint.nominalAt(repaint.oldestBeat) +
        oldestPitch * (rowH == 0 ? 0 : threadKnotDrop / rowH);
    final knotX =
        data.spineCenterX +
        threadWaveOffset(
          knotNominal - repaint.originNominal,
          singleSide: data.singleSide,
        );
    final metric = path.computeMetrics().first;
    final len = metric.length;
    double y(double d) => metric.getTangentForOffset(d)!.position.dy;
    double loHi(double t, bool ge) {
      if (ge ? y(0) >= t : y(len) <= t) return ge ? 0 : len;
      if (ge ? y(len) < t : y(0) > t) return ge ? len : 0;
      var a = 0.0, b = len;
      while (b - a > threadArcSearchStep) {
        final m = (a + b) / 2;
        if (ge ? y(m) < t : y(m) > t) {
          a = m;
        } else {
          b = m;
        }
      }
      return ge ? b : a;
    }

    return _arcNearest(
      metric,
      Offset(knotX, knotY),
      loHi(top, true),
      loHi(top + rowH, false),
    );
  }

  Offset? _knotOnPath(Path path, double knotArc) {
    if (knotArc <= 0) return null;
    final metric = path.computeMetrics().first;
    return metric.getTangentForOffset(knotArc)?.position;
  }

  double _arcNearest(
    PathMetric metric,
    Offset point,
    double arcMin,
    double arcMax,
  ) {
    var best = arcMin;
    var nearest = double.infinity;
    for (var d = arcMin; d <= arcMax; d += threadArcSearchStep) {
      final tangent = metric.getTangentForOffset(math.min(d, metric.length));
      if (tangent == null) continue;
      final gap = (tangent.position - point).distance;
      if (gap >= nearest) continue;
      nearest = gap;
      best = d;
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
