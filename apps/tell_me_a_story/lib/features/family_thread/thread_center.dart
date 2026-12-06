import 'dart:math' as math;

abstract final class ThreadCenter {
  static double pad(double viewport, double extent) {
    return ((viewport - extent) / 2).clamp(0.0, double.infinity);
  }

  static double centerOffset(
    int index,
    int count,
    double viewport,
    double extent,
  ) {
    if (count == 0) return 0;
    final inset = pad(viewport, extent);
    final raw = inset + index * extent + extent / 2 - viewport / 2;
    final maxScroll = math.max(0.0, inset * 2 + count * extent - viewport);
    return raw.clamp(0.0, maxScroll);
  }

  static int nearestIndex(
    double offset,
    int count,
    double viewport,
    double extent,
  ) {
    if (count <= 0 || extent <= 0) return 0;
    final inset = pad(viewport, extent);
    final center = offset + viewport / 2;
    return ((center - inset - extent / 2) / extent).round().clamp(0, count - 1);
  }
}

/// Sub-pixel gap. Corrections, reveal retargets, and nearest-row ties
/// ignore anything smaller.
const threadPixelEpsilon = 0.5;

/// Same threshold as [threadPixelEpsilon]. The name marks a nearest-row tie.
const _tiePx = threadPixelEpsilon;

/// Nearest eligible row.
///
/// [held] wins while the focus line lies inside its box, even when another
/// row's centre is closer.
int nearestOnScreen({
  required List<({int index, double centerY})> built,
  required double focusLineY,
  required bool Function(int index) eligible,
  ({int index, double top, double bottom})? held,
}) {
  if (held != null &&
      eligible(held.index) &&
      focusLineY >= held.top &&
      focusLineY <= held.bottom) {
    return held.index;
  }
  var best = -1;
  var bestDistance = double.infinity;
  for (final row in built) {
    if (!eligible(row.index)) continue;
    final distance = (row.centerY - focusLineY).abs();
    if (distance < bestDistance) {
      best = row.index;
      bestDistance = distance;
    } else if (row.index > best && (distance - bestDistance).abs() <= _tiePx) {
      best = row.index;
    }
  }
  return best;
}
