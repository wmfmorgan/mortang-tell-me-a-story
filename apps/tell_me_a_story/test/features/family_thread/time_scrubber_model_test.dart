import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tell_me_a_story/data/stories_api.dart';
import 'package:tell_me_a_story/features/family_thread/family_thread_copy.dart';
import 'package:tell_me_a_story/features/family_thread/thread_filter.dart';
import 'package:tell_me_a_story/features/family_thread/time_scrubber_model.dart';

void main() {
  test('ticks run oldest to newest whatever the input order', () {
    final model = TimeScrubberModel.build([
      _story('now', 2021),
      _story('early', 1952),
      _story('mid', 1964),
    ], ThreadFilter.cleared);

    expect(
      [for (var i = 0; i < model.tickCount; i++) model.decadeAt(i)],
      [1950, 1960, 1970, 1980, 1990, 2000, 2010, 2020],
    );
  });

  test('every decade from oldest to newest gets one evenly spaced slot', () {
    final model = TimeScrubberModel.build([
      _story('early', 1952),
      _story('mid', 1964),
      _story('now', 2021),
    ], ThreadFilter.cleared);

    expect(model.tickCount, 8);
    expect(
      [for (var i = 0; i < model.tickCount; i++) model.decadeAt(i)],
      [1950, 1960, 1970, 1980, 1990, 2000, 2010, 2020],
    );
    expect(model.centerFraction(1950), closeTo(0.5 / 8, 1e-9));
    expect(model.centerFraction(1960), closeTo(1.5 / 8, 1e-9));
    expect(model.centerFraction(2020), closeTo(7.5 / 8, 1e-9));
  });

  test('slotOf returns the decade index', () {
    final model = TimeScrubberModel.build([
      _story('early', 1952),
      _story('mid', 1964),
      _story('now', 2021),
    ], ThreadFilter.cleared);

    expect(model.slotOf(1950), 0);
    expect(model.slotOf(1990), 4);
    expect(model.slotOf(2020), 7);
  });

  test('empty decades are included and ineligible', () {
    final model = TimeScrubberModel.build([
      _story('early', 1952),
      _story('mid', 1964),
      _story('now', 2021),
    ], ThreadFilter.cleared);

    expect(model.decadeAt(2), 1970);
    expect(model.totalAt(2), 0);
    expect(model.isEligibleAt(2), isFalse);
    expect(model.isEligibleAt(0), isTrue);
    expect(model.isEligibleAt(1), isTrue);
    expect(model.isEligibleAt(7), isTrue);
  });

  test('eligible means at least one matching story', () {
    const filter = ThreadFilter(personIds: {'ada'});
    final model = TimeScrubberModel.build([
      _story('early', 1952, personId: 'ada'),
      _story('other', 1964, personId: 'bea'),
      _story('now', 2022, personId: 'ada'),
    ], filter);

    expect(model.isEligibleAt(0), isTrue);
    expect(model.decadeAt(1), 1960);
    expect(model.matchedAt(1), 0);
    expect(model.isEligibleAt(1), isFalse);
    expect(model.isEligibleAt(model.tickCount - 1), isTrue);
  });

  test('tap on an ineligible slot picks the nearest eligible decade story', () {
    const filter = ThreadFilter(personIds: {'ada'});
    final model = TimeScrubberModel.build([
      _story('far', 1951, personId: 'ada'),
      _story('mid', 1955, personId: 'ada'),
      _story('other', 1964, personId: 'bea'),
      _story('now', 2022, personId: 'ada'),
    ], filter);

    final picked = model.tapPick(0.1875, 'now');

    expect(picked?.id, 'mid');
    expect(TimeScrubberModel.decadeMidpoint(1960), DateTime.utc(1965));
  });

  test('nearest eligible decade is chosen for an ineligible tap', () {
    const filter = ThreadFilter(personIds: {'ada'});
    final model = TimeScrubberModel.build([
      _story('early', 1952, personId: 'ada'),
      _story('gap', 1984, personId: 'bea'),
      _story('now', 2022, personId: 'ada'),
    ], filter);

    expect(model.decadeAt(3), 1980);
    expect(model.isEligibleAt(3), isFalse);
    expect(model.nearestEligibleIndex(3), 0);
    expect(model.tapPick(model.centerFraction(1980), 'now')?.id, 'early');
  });

  test('ineligible decades are skipped by tap and keys', () {
    const filter = ThreadFilter(personIds: {'ada'});
    final model = TimeScrubberModel.build([
      _story('y1950', 1952, personId: 'ada'),
      _story('gap', 1964, personId: 'bea'),
      _story('y1970', 1974, personId: 'ada'),
      _story('y1990', 1994, personId: 'ada'),
    ], filter);

    expect(model.tapPick(model.centerFraction(1960), 'y1950')?.id, 'y1950');
    expect(
      model.stepId(
        'y1950',
        TimeScrubberModel.keyDelta(LogicalKeyboardKey.arrowDown)!,
      ),
      'y1970',
    );
    expect(
      model.stepId(
        'y1970',
        TimeScrubberModel.keyDelta(LogicalKeyboardKey.arrowUp)!,
      ),
      'y1950',
    );
  });

  test('centerFraction is even, not sized by story count', () {
    final model = TimeScrubberModel.build([
      _story('a', 1952),
      _story('b', 1953),
      _story('c', 1954),
      _story('d', 1955),
      _story('e', 1964),
    ], ThreadFilter.cleared);

    expect(model.tickCount, 2);
    expect(model.totalAt(0), 4);
    expect(model.totalAt(1), 1);
    expect(model.centerFraction(1950), closeTo(0.25, 1e-9));
    expect(model.centerFraction(1960), closeTo(0.75, 1e-9));
  });

  test('Home and End resolve to the oldest and newest eligible decade', () {
    const filter = ThreadFilter(personIds: {'ada'});
    final model = TimeScrubberModel.build([
      _story('old', 1952, personId: 'bea'),
      _story('first', 1964, personId: 'ada'),
      _story('mid', 1984, personId: 'ada'),
      _story('last', 2004, personId: 'ada'),
      _story('new', 2022, personId: 'bea'),
    ], filter);

    expect(
      model.stepId('mid', TimeScrubberModel.keyDelta(LogicalKeyboardKey.home)!),
      'first',
    );
    expect(
      model.stepId('mid', TimeScrubberModel.keyDelta(LogicalKeyboardKey.end)!),
      'last',
    );
  });

  test('PageUp and PageDown step two eligible decades', () {
    const filter = ThreadFilter(personIds: {'ada'});
    final model = TimeScrubberModel.build([
      _story('y1950', 1952, personId: 'ada'),
      _story('gap', 1964, personId: 'bea'),
      _story('y1970', 1974, personId: 'ada'),
      _story('y1980', 1984, personId: 'ada'),
      _story('y1990', 1994, personId: 'ada'),
    ], filter);

    expect(
      model.stepId(
        'y1950',
        TimeScrubberModel.keyDelta(LogicalKeyboardKey.pageDown)!,
      ),
      'y1980',
    );
    expect(
      model.stepId(
        'y1990',
        TimeScrubberModel.keyDelta(LogicalKeyboardKey.pageUp)!,
      ),
      'y1970',
    );
  });

  test('decadeMidpoint(1960) == DateTime.utc(1965)', () {
    expect(TimeScrubberModel.decadeMidpoint(1960), DateTime.utc(1965));
  });

  test('scrubberTick returns full {yyyy}s and never a leading apostrophe', () {
    expect(FamilyThreadCopy.scrubberTick(1990), '1990s');
    expect(FamilyThreadCopy.scrubberTick(1950), '1950s');
    expect(FamilyThreadCopy.scrubberTick(1990).startsWith("'"), isFalse);
  });

  test('a drag that lands on an unmatched story picks the nearest match', () {
    const filter = ThreadFilter(personIds: {'ada'});
    final model = TimeScrubberModel.build([
      _story('early', 1952, personId: 'ada'),
      _story('middle', 1994, personId: 'bea'),
      _story('now', 2022, personId: 'ada'),
    ], filter);

    expect(model.dragPick(0.5)?.id, 'now');
  });

  test('first and last eligible indices skip ineligible ends', () {
    const filter = ThreadFilter(personIds: {'ada'});
    final model = TimeScrubberModel.build([
      _story('old', 1952, personId: 'bea'),
      _story('first', 1964, personId: 'ada'),
      _story('last', 2004, personId: 'ada'),
      _story('new', 2022, personId: 'bea'),
    ], filter);

    expect(model.decadeAt(0), 1950);
    expect(model.firstEligibleIndex, 1);
    expect(model.lastEligibleIndex, 5);
    expect(model.clampEligibleIndex(-2), 1);
    expect(model.clampEligibleIndex(9), 5);
    expect(model.clampEligibleIndex(3.4), closeTo(3.4, 1e-9));
  });

  test('pointer Y maps to a continuous chip index and back', () {
    const pitch = 44.0;
    expect(
      TimeScrubberModel.indexFromChipCenterDy(22, pitch),
      closeTo(0, 1e-9),
    );
    expect(
      TimeScrubberModel.indexFromChipCenterDy(66, pitch),
      closeTo(1, 1e-9),
    );
    expect(
      TimeScrubberModel.indexFromChipCenterDy(44, pitch),
      closeTo(0.5, 1e-9),
    );
    expect(
      TimeScrubberModel.chipCenterDyFromIndex(0.5, pitch),
      closeTo(44, 1e-9),
    );
    expect(
      TimeScrubberModel.chipCenterDyFromIndex(
        TimeScrubberModel.indexFromChipCenterDy(50, pitch),
        pitch,
      ),
      closeTo(50, 1e-9),
    );
  });

  test('release under 50 pt/s snaps to the nearest eligible decade', () {
    const filter = ThreadFilter(personIds: {'ada'});
    final model = TimeScrubberModel.build([
      _story('y1950', 1952, personId: 'ada'),
      _story('gap', 1964, personId: 'bea'),
      _story('y1970', 1974, personId: 'ada'),
      _story('y1990', 1994, personId: 'ada'),
    ], filter);

    expect(model.snapEligibleIndex(1.4, velocityDyPtPerSec: 49, pitch: 44), 0);
    expect(
      model.snapEligibleIndex(1.6, velocityDyPtPerSec: -49.9, pitch: 44),
      2,
    );
  });

  test('release at or above 50 pt/s projects v times 0.25 seconds', () {
    final model = TimeScrubberModel.build([
      _story('y1950', 1952),
      _story('y1960', 1964),
      _story('y1970', 1974),
      _story('y1980', 1984),
    ], ThreadFilter.cleared);
    const pitch = 40.0;
    const release = 1.0;
    const velocity = 200.0;
    final projected = model.projectedIndex(release, velocity, pitch);
    final releasePt = TimeScrubberModel.chipCenterDyFromIndex(release, pitch);
    expect(
      projected,
      closeTo(
        model.clampEligibleIndex(
          TimeScrubberModel.indexFromChipCenterDy(
            releasePt + velocity * 0.25,
            pitch,
          ),
        ),
        1e-9,
      ),
    );
    expect(
      model.snapEligibleIndex(
        release,
        velocityDyPtPerSec: velocity,
        pitch: pitch,
      ),
      model.nearestEligibleIndex(projected.round()),
    );
    expect(
      model.snapEligibleIndex(
        release,
        velocityDyPtPerSec: velocity,
        pitch: pitch,
      ),
      isNot(1),
    );
  });

  test('projection clamps to the first and last eligible decade', () {
    const filter = ThreadFilter(personIds: {'ada'});
    final model = TimeScrubberModel.build([
      _story('old', 1952, personId: 'bea'),
      _story('first', 1964, personId: 'ada'),
      _story('last', 2004, personId: 'ada'),
      _story('new', 2022, personId: 'bea'),
    ], filter);

    expect(model.projectedIndex(1, -4000, 44), 1);
    expect(model.projectedIndex(5, 4000, 44), 5);
  });

  test('glide duration is 250 plus 25 per decade capped at 450 ms', () {
    final model = TimeScrubberModel.build([
      _story('a', 1952),
      _story('b', 2022),
    ], ThreadFilter.cleared);

    expect(model.glideDuration(0, 0), const Duration(milliseconds: 250));
    expect(model.glideDuration(0, 1), const Duration(milliseconds: 275));
    expect(model.glideDuration(0, 8), const Duration(milliseconds: 450));
    expect(model.glideDuration(7, 0), const Duration(milliseconds: 425));
  });

  test(
    'previewStoryAtIndex picks the nearest matching story in that decade',
    () {
      const filter = ThreadFilter(personIds: {'ada'});
      final model = TimeScrubberModel.build([
        _story('far', 1951, personId: 'ada'),
        _story('mid', 1955, personId: 'ada'),
        _story('other', 1964, personId: 'bea'),
        _story('now', 2022, personId: 'ada'),
      ], filter);

      expect(model.previewStoryAtIndex(0.2)?.id, 'mid');
      expect(model.previewStoryAtIndex(1.0)?.id, isNotNull);
      expect(model.previewStoryAtIndex(7.0)?.id, 'now');
    },
  );

  test('minYear and maxYear span every loaded published story', () {
    final model = TimeScrubberModel.build([
      _story('now', 2024),
      _story('early', 1952),
      _story('mid', 1975),
    ], ThreadFilter.cleared);

    expect(model.minYear, 1952);
    expect(model.maxYear, 2024);
  });

  test('jumpStoryIdForYear clamps out of range and picks nearest in time', () {
    final model = TimeScrubberModel.build([
      _story('early', 1952),
      _story('mid', 1975),
      _story('now', 2024),
    ], ThreadFilter.cleared);

    expect(model.jumpStoryIdForYear(1800), 'early');
    expect(model.jumpStoryIdForYear(3000), 'now');
    expect(model.jumpStoryIdForYear(1975), 'mid');
  });

  test('jumpStoryIdForYear uses only stories the filter keeps', () {
    final model = TimeScrubberModel.build([
      _story('old', 1952, personId: 'ada'),
      _story('mid', 1976, personId: 'ada'),
      _story('late', 1995, personId: 'bea'),
    ], const ThreadFilter(personIds: {'ada'}));

    expect(model.minYear, 1952);
    expect(model.maxYear, 1995);
    expect(model.jumpStoryIdForYear(1995), 'mid');
  });

  test('jumpStoryIdForYear is null when no story matches the filter', () {
    final model = TimeScrubberModel.build([
      _story('old', 1952, personId: 'ada'),
      _story('now', 2024, personId: 'ada'),
    ], const ThreadFilter(personIds: {'bea'}));

    expect(model.jumpStoryIdForYear(1975), isNull);
  });
}

Story _story(String id, int year, {String personId = 'ada'}) {
  return Story(
    id: id,
    familyId: 'fam-1',
    authorId: 'author',
    status: StoryStatus.published,
    timeframeStart: DateTime.utc(year, 6, 1),
    datePrecision: StoryDatePrecision.year,
    title: id,
    personIds: [personId],
  );
}
