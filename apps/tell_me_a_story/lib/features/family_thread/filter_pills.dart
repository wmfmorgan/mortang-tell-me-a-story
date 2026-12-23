import 'package:flutter/material.dart';

import '../../core/theme/album_theme.dart';
import 'family_thread_copy.dart';
import 'thread_filter.dart';

class FilterPills extends StatelessWidget {
  const FilterPills({
    super.key,
    required this.filter,
    required this.personLabels,
    required this.placeLabels,
    required this.onChanged,
    this.threadToolbarAligned = false,
  });

  final ThreadFilter filter;
  final Map<String, String> personLabels;
  final Map<String, String> placeLabels;
  final ValueChanged<ThreadFilter> onChanged;
  final bool threadToolbarAligned;

  @override
  Widget build(BuildContext context) {
    final pills = _pillsOf(filter, personLabels, placeLabels);
    final horizontal = threadToolbarAligned ? 24.0 : 8.0;
    return Padding(
      padding: EdgeInsets.fromLTRB(horizontal, 0, horizontal, 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Wrap(
              spacing: 8,
              runSpacing: 4,
              alignment: WrapAlignment.start,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                for (final pill in pills)
                  _PillView(pill: pill, onChanged: onChanged),
                TextButton(
                  onPressed: () => onChanged(ThreadFilter.cleared),
                  style: TextButton.styleFrom(
                    foregroundColor: albumTerracotta,
                    minimumSize: const Size(44, 44),
                  ),
                  child: const Text(FamilyThreadCopy.clearFilters),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PillView extends StatelessWidget {
  const _PillView({required this.pill, required this.onChanged});

  final _Pill pill;
  final ValueChanged<ThreadFilter> onChanged;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: sageTint,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: albumPillBorder),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 12),
            child: Text(
              pill.label,
              style: Theme.of(context).textTheme.labelLarge,
            ),
          ),
          Semantics(
            button: true,
            label: FamilyThreadCopy.removeFilter(pill.label),
            child: SizedBox(
              width: 44,
              height: 44,
              child: InkWell(
                onTap: () => onChanged(pill.next),
                child: const ExcludeSemantics(
                  child: Icon(Icons.close, size: 18, color: albumInk),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

typedef _Pill = ({String label, ThreadFilter next});

List<_Pill> _pillsOf(
  ThreadFilter filter,
  Map<String, String> personLabels,
  Map<String, String> placeLabels,
) {
  return [
    ..._searchPills(filter),
    ..._idPills(
      filter,
      filter.personIds,
      personLabels,
      (current, id) => current.withoutPerson(id),
    ),
    ..._idPills(
      filter,
      filter.placeIds,
      placeLabels,
      (current, id) => current.withoutPlace(id),
    ),
    ..._decadePills(filter),
  ];
}

List<_Pill> _searchPills(ThreadFilter filter) {
  final query = filter.search.trim();
  if (query.isEmpty) return const [];
  return [(label: query, next: filter.copyWith(clearSearch: true))];
}

List<_Pill> _decadePills(ThreadFilter filter) {
  final from = filter.decadeFrom;
  final to = filter.decadeTo;
  if (from == null && to == null) return const [];
  final start = from ?? to!;
  final end = to ?? from!;
  return [
    (
      label: FamilyThreadCopy.decadeRange(start, end),
      next: filter.copyWith(clearDecade: true),
    ),
  ];
}

List<_Pill> _idPills(
  ThreadFilter filter,
  Set<String> ids,
  Map<String, String> labels,
  ThreadFilter Function(ThreadFilter filter, String id) next,
) {
  final ordered = [...ids]
    ..sort((a, b) {
      final byLabel = _label(labels, a).compareTo(_label(labels, b));
      if (byLabel != 0) return byLabel;
      return a.compareTo(b);
    });
  return [
    for (final id in ordered)
      (label: _label(labels, id), next: next(filter, id)),
  ];
}

String _label(Map<String, String> labels, String id) => labels[id] ?? id;
