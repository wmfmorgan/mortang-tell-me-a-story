import 'package:flutter/services.dart';

import '../../data/stories_api.dart';
import 'thread_beat_model.dart';
import 'thread_filter.dart';
import 'thread_focus.dart';

/// Decade slots and the story a tap, drag, or key step lands on.
///
/// Every decade from the oldest story decade to the newest gets one slot,
/// including empty decades. Eligible means at least one matching story.
/// The caller can pass stories in any order. Stories inside one decade keep
/// the order they arrived in.
class TimeScrubberModel {
  TimeScrubberModel._({
    required this._ticks,
    required this._ordered,
    required this._matched,
    required this._matchedIds,
    required this.span,
  });

  factory TimeScrubberModel.build(List<Story> stories, ThreadFilter filter) {
    final grouped = <int, List<Story>>{};
    for (final story in stories) {
      (grouped[threadDecadeOf(story)] ??= <Story>[]).add(story);
    }
    if (grouped.isEmpty) {
      return TimeScrubberModel._(
        ticks: const [],
        ordered: const [],
        matched: const [],
        matchedIds: const {},
        span: 0,
      );
    }
    final decades = grouped.keys.toList()..sort();
    final ticks = <_Tick>[];
    final ordered = <Story>[];
    final matched = <Story>[];
    var span = 0;
    for (var decade = decades.first; decade <= decades.last; decade += 10) {
      final tick = _Tick(decade, grouped[decade] ?? const <Story>[], filter);
      ticks.add(tick);
      ordered.addAll(tick.stories);
      matched.addAll(tick.matchedStories);
      span += tick.total;
    }
    return TimeScrubberModel._(
      ticks: ticks,
      ordered: ordered,
      matched: matched,
      matchedIds: {for (final story in matched) story.id},
      span: span,
    );
  }

  final List<_Tick> _ticks;
  final List<Story> _ordered;
  final List<Story> _matched;
  final Set<String> _matchedIds;
  final int span;

  int get tickCount => _ticks.length;

  bool get isEmpty => _ticks.isEmpty;

  int get minYear => _yearBound(oldest: true);

  int get maxYear => _yearBound(oldest: false);

  int _yearBound({required bool oldest}) {
    if (_ordered.isEmpty) return 0;
    var year = _ordered.first.publishedStart.year;
    for (final story in _ordered) {
      final next = story.publishedStart.year;
      if (oldest ? next < year : next > year) year = next;
    }
    return year;
  }

  /// Clamp [year] to the loaded span, then the nearest matching story to 1 July.
  String? jumpStoryIdForYear(int year) {
    if (_matched.isEmpty) return null;
    final clamped = year.clamp(minYear, maxYear);
    return ThreadFocus.nearestInTime(_matched, DateTime.utc(clamped, 7, 1))?.id;
  }

  int get firstEligibleIndex => _firstEligible() ?? 0;

  int get lastEligibleIndex =>
      _lastEligible() ?? (tickCount == 0 ? 0 : tickCount - 1);

  double clampEligibleIndex(double index) {
    if (_ticks.isEmpty) return 0;
    return index.clamp(
      firstEligibleIndex.toDouble(),
      lastEligibleIndex.toDouble(),
    );
  }

  static double indexFromChipCenterDy(double dy, double pitch) {
    if (pitch <= 0) return 0;
    return dy / pitch - 0.5;
  }

  static double chipCenterDyFromIndex(double index, double pitch) {
    return (index + 0.5) * pitch;
  }

  /// Centred-dial row shift so [chipIndex] sits on the pill centre.
  static double centredDialShift(double chipIndex, double pitch) {
    return -(chipIndex + 0.5) * pitch;
  }

  static double indexFromCentredTap({
    required double local,
    required double centre,
    required double chipIndex,
    required double pitch,
  }) {
    if (pitch <= 0) return chipIndex;
    return chipIndex + (local - centre) / pitch;
  }

  double projectedIndex(
    double releaseIndex,
    double velocityDyPtPerSec,
    double pitch,
  ) {
    final releasePt = chipCenterDyFromIndex(releaseIndex, pitch);
    final projectedPt = releasePt + velocityDyPtPerSec * 0.25;
    return clampEligibleIndex(indexFromChipCenterDy(projectedPt, pitch));
  }

  int snapEligibleIndex(
    double index, {
    required double velocityDyPtPerSec,
    required double pitch,
  }) {
    final target = velocityDyPtPerSec.abs() < 50
        ? index
        : projectedIndex(index, velocityDyPtPerSec, pitch);
    if (_ticks.isEmpty) return 0;
    return nearestEligibleIndex(target.round().clamp(0, _ticks.length - 1));
  }

  Duration glideDuration(int fromEligible, int toEligible) {
    final ms = (250 + 25 * (toEligible - fromEligible).abs()).clamp(250, 450);
    return Duration(milliseconds: ms);
  }

  Story? previewStoryAtIndex(double index) {
    if (_ticks.isEmpty) return null;
    final slot = nearestEligibleIndex(
      index.round().clamp(0, _ticks.length - 1),
    );
    if (!isEligibleAt(slot)) return null;
    return ThreadFocus.nearestInTime(
      _ticks[slot].matchedStories,
      decadeMidpoint(_ticks[slot].decade),
    );
  }

  int decadeAt(int index) => _ticks[index].decade;

  int totalAt(int index) => _ticks[index].total;

  int matchedAt(int index) => _ticks[index].matched;

  bool isEligibleAt(int index) => _ticks[index].matched >= 1;

  int showingDecade(String? focusId) => _ticks[_decadeIndex(focusId)].decade;

  int slotOf(int decade) {
    for (var i = 0; i < _ticks.length; i++) {
      if (_ticks[i].decade == decade) return i;
    }
    return _ticks.isEmpty ? 0 : _ticks.length - 1;
  }

  /// Middle of a decade. 1990 becomes 1 Jan 1995, the anchor when that
  /// decade has no story the filter keeps.
  static DateTime decadeMidpoint(int decade) => DateTime.utc(decade + 5);

  /// Nearest eligible slot to [index] in decade time. Ties pick the older
  /// decade. Returns [index] when no slot is eligible.
  int nearestEligibleIndex(int index) {
    if (_ticks.isEmpty) return 0;
    final from = index.clamp(0, _ticks.length - 1);
    if (isEligibleAt(from)) return from;
    var best = from;
    int? bestDistance;
    for (var i = 0; i < _ticks.length; i++) {
      if (!isEligibleAt(i)) continue;
      final distance = (_ticks[i].decade - _ticks[from].decade).abs();
      if (bestDistance == null || distance < bestDistance) {
        best = i;
        bestDistance = distance;
      }
    }
    return best;
  }

  Story? tapPick(double t, String? focusId) {
    if (_ticks.isEmpty) return null;
    final index = nearestEligibleIndex(_slotAt(t));
    if (!isEligibleAt(index)) return null;
    final tick = _ticks[index];
    return ThreadFocus.nearestInTime(tick.matchedStories, _anchor(focusId));
  }

  Story? dragPick(double t) {
    if (_ordered.isEmpty) return null;
    final story = _ordered[_spot(t, _ordered.length)];
    if (_matchedIds.contains(story.id)) return story;
    return ThreadFocus.nearestInTime(_matched, story.publishedStart);
  }

  String? stepId(String? focusId, int delta) {
    if (_ticks.isEmpty || delta == 0) return null;
    if (delta == homeDelta) return _eligibleEndId(focusId, oldest: true);
    if (delta == endDelta) return _eligibleEndId(focusId, oldest: false);
    var index = _decadeIndex(focusId);
    final toward = delta < 0 ? -1 : 1;
    var left = delta.abs();
    while (left > 0) {
      final next = _matchingStep(index, toward);
      if (next == null) break;
      index = next;
      left -= 1;
    }
    return ThreadFocus.nearestInTime(
      _ticks[index].matchedStories,
      _anchor(focusId),
    )?.id;
  }

  double centerFraction(int decade) {
    if (_ticks.isEmpty) return 0;
    for (var i = 0; i < _ticks.length; i++) {
      if (_ticks[i].decade == decade) return (i + 0.5) / _ticks.length;
    }
    return 1;
  }

  static double handleStart(double span, double fraction) {
    final room = span - _handleExtent;
    if (room <= 0) return 0;
    return (span * fraction - _handleExtent / 2).clamp(0.0, room);
  }

  static const int homeDelta = -1 << 20;
  static const int endDelta = 1 << 20;

  static int? keyDelta(LogicalKeyboardKey key) {
    return switch (key) {
      LogicalKeyboardKey.arrowUp || LogicalKeyboardKey.arrowLeft => -1,
      LogicalKeyboardKey.arrowDown || LogicalKeyboardKey.arrowRight => 1,
      LogicalKeyboardKey.pageUp => -2,
      LogicalKeyboardKey.pageDown => 2,
      LogicalKeyboardKey.home => homeDelta,
      LogicalKeyboardKey.end => endDelta,
      _ => null,
    };
  }

  int _decadeIndex(String? focusId) {
    for (var i = 0; i < _ticks.length; i++) {
      if (_ticks[i].stories.any((story) => story.id == focusId)) return i;
    }
    return _ticks.length - 1;
  }

  int? _matchingStep(int index, int toward) {
    var next = index + toward;
    while (next >= 0 && next < _ticks.length && !isEligibleAt(next)) {
      next += toward;
    }
    if (next < 0 || next >= _ticks.length) return null;
    return next;
  }

  int _slotAt(double t) {
    if (_ticks.length <= 1) return 0;
    final clamped = t.clamp(0.0, 1.0);
    if (clamped >= 1.0) return _ticks.length - 1;
    return (clamped * _ticks.length).floor();
  }

  String? _eligibleEndId(String? focusId, {required bool oldest}) {
    final index = oldest ? _firstEligible() : _lastEligible();
    if (index == null) return null;
    return ThreadFocus.nearestInTime(
      _ticks[index].matchedStories,
      _anchor(focusId),
    )?.id;
  }

  int? _firstEligible() {
    for (var i = 0; i < _ticks.length; i++) {
      if (isEligibleAt(i)) return i;
    }
    return null;
  }

  int? _lastEligible() {
    for (var i = _ticks.length - 1; i >= 0; i--) {
      if (isEligibleAt(i)) return i;
    }
    return null;
  }

  DateTime _anchor(String? focusId) {
    for (final story in _ordered) {
      if (story.id == focusId) return story.publishedStart;
    }
    return _ordered.last.publishedStart;
  }
}

class _Tick {
  _Tick(this.decade, this.stories, ThreadFilter filter)
    : matchedStories = [
        for (final story in stories)
          if (filter.matches(story)) story,
      ];

  final int decade;
  final List<Story> stories;
  final List<Story> matchedStories;

  int get total => stories.length;

  int get matched => matchedStories.length;
}

const _handleExtent = 44.0;

int _spot(double t, int count) {
  if (count <= 1) return 0;
  return (t.clamp(0.0, 1.0) * (count - 1)).round().clamp(0, count - 1);
}
