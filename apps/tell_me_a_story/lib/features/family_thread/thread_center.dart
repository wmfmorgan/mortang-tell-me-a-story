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
