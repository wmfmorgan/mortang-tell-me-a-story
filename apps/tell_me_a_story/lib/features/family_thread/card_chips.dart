import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/theme/album_theme.dart';
import 'family_thread_copy.dart';

const _height = 28.0;
const _pad = 8.0;
const _iconSize = 16.0;
const _iconGap = 4.0;
const _gap = 8.0;
const _radius = 8.0;

typedef _Chip = ({String label, IconData? icon});

class CardChips extends StatelessWidget {
  const CardChips({
    super.key,
    required this.people,
    required this.maxWidth,
    this.place,
    this.maxRows = 2,
  });

  final List<String> people;
  final String? place;
  final double maxWidth;
  final int maxRows;

  @override
  Widget build(BuildContext context) {
    final rows = _rows(context);
    if (rows.isEmpty) return const SizedBox.shrink();
    final scaler = MediaQuery.textScalerOf(context);
    final height = scaler.scale(_height);
    return ExcludeFocus(
      child: ExcludeSemantics(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var i = 0; i < rows.length; i++) ...[
              if (i > 0) const SizedBox(height: _gap),
              _row(context, rows[i], height, scaler),
            ],
          ],
        ),
      ),
    );
  }

  List<List<_Chip>> _rows(BuildContext context) {
    final all = _entries();
    if (all.isEmpty) return const [];
    final scaler = MediaQuery.textScalerOf(context);
    final shown = _fitted(context, all, scaler);
    final widths = [for (final chip in shown) _width(context, chip, scaler)];
    return [
      for (final indexes in _groups(widths))
        [for (final index in indexes) shown[index]],
    ];
  }

  List<_Chip> _entries() {
    final placeLabel = place?.trim() ?? '';
    return [
      for (final name in people)
        if (name.trim().isNotEmpty) (label: name.trim(), icon: Icons.person),
      if (placeLabel.isNotEmpty) (label: placeLabel, icon: Icons.location_on),
    ];
  }

  List<_Chip> _fitted(
    BuildContext context,
    List<_Chip> all,
    TextScaler scaler,
  ) {
    if (!maxWidth.isFinite) return all;
    final widths = [for (final chip in all) _width(context, chip, scaler)];
    if (_groups(widths).length <= maxRows) return all;
    for (var keep = all.length - 1; keep >= 0; keep--) {
      final overflow = _overflow(all.length - keep);
      final candidate = [
        ...widths.take(keep),
        _width(context, overflow, scaler),
      ];
      if (_groups(candidate).length <= maxRows) {
        return [...all.take(keep), overflow];
      }
    }
    return [_overflow(all.length)];
  }

  List<List<int>> _groups(List<double> widths) {
    final rows = <List<int>>[[]];
    var used = 0.0;
    for (var i = 0; i < widths.length; i++) {
      final gap = rows.last.isEmpty ? 0.0 : _gap;
      final next = used + gap + widths[i];
      if (rows.last.isNotEmpty && next > maxWidth) {
        rows.add([i]);
        used = widths[i];
        continue;
      }
      rows.last.add(i);
      used = next;
    }
    return rows;
  }

  _Chip _overflow(int count) =>
      (label: FamilyThreadCopy.chipOverflow(count), icon: null);

  Widget _row(
    BuildContext context,
    List<_Chip> chips,
    double height,
    TextScaler scaler,
  ) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < chips.length; i++) ...[
          if (i > 0) const SizedBox(width: _gap),
          _face(context, chips[i], height, scaler),
        ],
      ],
    );
  }

  Widget _face(
    BuildContext context,
    _Chip chip,
    double height,
    TextScaler scaler,
  ) {
    final icon = chip.icon;
    final tight = maxWidth.isFinite && _width(context, chip, scaler) > maxWidth;
    final label = Text(
      chip.label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: _label(),
    );
    return SizedBox(
      width: tight ? maxWidth : null,
      height: height,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: albumPillFill,
          borderRadius: BorderRadius.circular(_radius),
          border: Border.all(color: albumPillBorder),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: _pad),
          child: Row(
            mainAxisSize: tight ? MainAxisSize.max : MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: scaler.scale(_iconSize), color: albumInk),
                const SizedBox(width: _iconGap),
              ],
              if (tight) Flexible(child: label) else label,
            ],
          ),
        ),
      ),
    );
  }
}

double _width(BuildContext context, _Chip chip, TextScaler scaler) {
  final painter = TextPainter(
    text: TextSpan(text: chip.label, style: _label()),
    textDirection: Directionality.of(context),
    textScaler: scaler,
    maxLines: 1,
  )..layout();
  final text = painter.width.ceilToDouble() + 2;
  painter.dispose();
  final icon = chip.icon == null ? 0.0 : scaler.scale(_iconSize) + _iconGap;
  return _pad + icon + text + _pad;
}

TextStyle _label() {
  return GoogleFonts.sourceSans3(fontSize: 13, height: 1, color: albumInk);
}
