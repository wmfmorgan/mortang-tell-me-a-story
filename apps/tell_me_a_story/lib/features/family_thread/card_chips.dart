import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/theme/album_theme.dart';
import 'family_thread_copy.dart';

const _chipHeight = 28.0;
const _chipPad = 8.0;
const _iconSize = 16.0;
const _iconGap = 4.0;
const _chipGap = 8.0;
const _chipFont = 13.0;
const _chipRadius = 8.0;
const _maxRows = 2;

class CardChips extends StatelessWidget {
  const CardChips({
    super.key,
    required this.people,
    required this.maxWidth,
    this.place,
  });

  final List<String> people;
  final String? place;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    final rows = _rows(context);
    if (rows.isEmpty) return const SizedBox.shrink();
    final height = MediaQuery.textScalerOf(context).scale(_chipHeight);
    return ExcludeFocus(
      child: ExcludeSemantics(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var i = 0; i < rows.length; i++) ...[
              if (i > 0) const SizedBox(height: _chipGap),
              _ChipRow(entries: rows[i], height: height, maxWidth: maxWidth),
            ],
          ],
        ),
      ),
    );
  }

  List<List<_ChipEntry>> _rows(BuildContext context) {
    final all = _entries();
    if (all.isEmpty || !maxWidth.isFinite) {
      return all.isEmpty ? const [] : [all];
    }
    final scaler = MediaQuery.textScalerOf(context);
    final shown = _fit(context, all, scaler);
    return _pack(context, shown, scaler);
  }

  List<_ChipEntry> _entries() {
    final placeLabel = place?.trim() ?? '';
    return [
      for (final name in people)
        if (name.trim().isNotEmpty)
          _ChipEntry(label: name.trim(), icon: Icons.person),
      if (placeLabel.isNotEmpty)
        _ChipEntry(label: placeLabel, icon: Icons.location_on),
    ];
  }

  List<_ChipEntry> _fit(
    BuildContext context,
    List<_ChipEntry> all,
    TextScaler scaler,
  ) {
    final widths = [
      for (final entry in all) _chipWidth(context, entry, scaler),
    ];
    if (_rowCount(widths) <= _maxRows) return all;
    for (var keep = all.length - 1; keep >= 0; keep--) {
      final overflow = _ChipEntry.overflow(all.length - keep);
      final candidate = [
        ...widths.take(keep),
        _chipWidth(context, overflow, scaler),
      ];
      if (_rowCount(candidate) <= _maxRows) {
        return [...all.take(keep), overflow];
      }
    }
    return [_ChipEntry.overflow(all.length)];
  }

  List<List<_ChipEntry>> _pack(
    BuildContext context,
    List<_ChipEntry> shown,
    TextScaler scaler,
  ) {
    final rows = <List<_ChipEntry>>[[]];
    var used = 0.0;
    for (final entry in shown) {
      final width = _chipWidth(context, entry, scaler);
      final gap = rows.last.isEmpty ? 0.0 : _chipGap;
      if (used + gap + width > maxWidth && rows.last.isNotEmpty) {
        rows.add([entry]);
        used = width;
        continue;
      }
      rows.last.add(entry);
      used += gap + width;
    }
    return rows;
  }

  int _rowCount(List<double> widths) {
    var rows = 1;
    var used = 0.0;
    for (final width in widths) {
      final gap = used == 0 ? 0.0 : _chipGap;
      if (used > 0 && used + gap + width > maxWidth) {
        rows += 1;
        used = width;
        continue;
      }
      used += gap + width;
    }
    return rows;
  }
}

class _ChipEntry {
  const _ChipEntry({
    required this.label,
    required this.icon,
    this.overflow = false,
  });

  final String label;
  final IconData icon;
  final bool overflow;

  factory _ChipEntry.overflow(int count) {
    return _ChipEntry(
      label: FamilyThreadCopy.chipOverflow(count),
      icon: Icons.person,
      overflow: true,
    );
  }
}

double _chipWidth(BuildContext context, _ChipEntry entry, TextScaler scaler) {
  final painter = TextPainter(
    text: TextSpan(text: entry.label, style: _chipLabel()),
    textDirection: Directionality.of(context),
    textScaler: scaler,
    maxLines: 1,
  )..layout();
  final text = painter.width.ceilToDouble() + 2;
  painter.dispose();
  final icon = entry.overflow ? 0.0 : scaler.scale(_iconSize) + _iconGap;
  return _chipPad + icon + text + _chipPad;
}

TextStyle _chipLabel() {
  return GoogleFonts.sourceSans3(
    fontSize: _chipFont,
    height: 1,
    color: albumInk,
  );
}

class _ChipRow extends StatelessWidget {
  const _ChipRow({
    required this.entries,
    required this.height,
    required this.maxWidth,
  });

  final List<_ChipEntry> entries;
  final double height;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < entries.length; i++) ...[
          if (i > 0) const SizedBox(width: _chipGap),
          _ChipFace(
            entry: entries[i],
            height: height,
            maxWidth: maxWidth,
            scaler: scaler,
          ),
        ],
      ],
    );
  }
}

class _ChipFace extends StatelessWidget {
  const _ChipFace({
    required this.entry,
    required this.height,
    required this.maxWidth,
    required this.scaler,
  });

  final _ChipEntry entry;
  final double height;
  final double maxWidth;
  final TextScaler scaler;

  @override
  Widget build(BuildContext context) {
    final natural = _chipWidth(context, entry, scaler);
    final tight = natural > maxWidth;
    return SizedBox(
      width: tight ? maxWidth : null,
      height: height,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: albumPillFill,
          borderRadius: BorderRadius.circular(_chipRadius),
          border: Border.all(color: albumPillBorder),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: _chipPad),
          child: _contents(tight),
        ),
      ),
    );
  }

  Widget _contents(bool tight) {
    final label = Text(
      entry.label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: _chipLabel(),
    );
    return Row(
      mainAxisSize: tight ? MainAxisSize.max : MainAxisSize.min,
      children: [
        if (!entry.overflow) ...[
          Icon(entry.icon, size: scaler.scale(_iconSize), color: albumInk),
          const SizedBox(width: _iconGap),
        ],
        if (tight) Expanded(child: label) else label,
      ],
    );
  }
}
