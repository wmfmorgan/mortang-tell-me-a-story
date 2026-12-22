import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/theme/album_theme.dart';
import 'family_thread_copy.dart';
import 'thread_row_metrics.dart';

const _height = 28.0;
const _pad = 8.0;
const _iconSize = 16.0;
const _iconGap = 4.0;
const _gap = 8.0;
const _radius = 8.0;

// Painted glyphs can pass TextPainter's ceil and overflow the row.
const _textSlack = 2.0;

typedef _Chip = ({String label, IconData? icon, double width});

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
    final scaler = MediaQuery.textScalerOf(context);
    final all = _entries(context, scaler);
    if (all.isEmpty) return const SizedBox.shrink();
    final rows = _fitted(context, all, scaler);
    final height = scaler.scale(_height);
    return ExcludeFocus(
      child: ExcludeSemantics(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var i = 0; i < rows.length; i++) ...[
              if (i > 0) const SizedBox(height: _gap),
              _row(rows[i], height, scaler),
            ],
          ],
        ),
      ),
    );
  }

  List<_Chip> _entries(BuildContext context, TextScaler scaler) {
    final placeLabel = place?.trim() ?? '';
    return [
      for (final name in people)
        if (name.trim().isNotEmpty)
          _chip(context, name.trim(), Icons.person, scaler),
      if (placeLabel.isNotEmpty)
        _chip(context, placeLabel, Icons.location_on, scaler),
    ];
  }

  List<List<_Chip>> _fitted(
    BuildContext context,
    List<_Chip> all,
    TextScaler scaler,
  ) {
    var rows = _groups(all);
    if (rows.length <= maxRows) return rows;
    for (var keep = all.length - 1; keep >= 0; keep--) {
      final hidden = all.length - keep;
      rows = _groups([
        ...all.take(keep),
        _chip(context, FamilyThreadCopy.chipOverflow(hidden), null, scaler),
      ]);
      if (rows.length <= maxRows) return rows;
    }
    return rows;
  }

  List<List<_Chip>> _groups(List<_Chip> chips) {
    final rows = <List<_Chip>>[[]];
    var used = 0.0;
    for (final chip in chips) {
      final gap = rows.last.isEmpty ? 0.0 : _gap;
      final next = used + gap + chip.width;
      if (rows.last.isNotEmpty && next > maxWidth) {
        rows.add([chip]);
        used = chip.width;
        continue;
      }
      rows.last.add(chip);
      used = next;
    }
    return rows;
  }

  _Chip _chip(
    BuildContext context,
    String label,
    IconData? icon,
    TextScaler scaler,
  ) {
    return (
      label: label,
      icon: icon,
      width: _width(context, label, icon, scaler),
    );
  }

  Widget _row(List<_Chip> chips, double height, TextScaler scaler) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < chips.length; i++) ...[
          if (i > 0) const SizedBox(width: _gap),
          _face(chips[i], height, scaler),
        ],
      ],
    );
  }

  Widget _face(_Chip chip, double height, TextScaler scaler) {
    final icon = chip.icon;
    final tight = chip.width > maxWidth;
    final label = Text(
      chip.label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: _labelStyle(),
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

double _width(
  BuildContext context,
  String label,
  IconData? icon,
  TextScaler scaler,
) {
  final painter = TextPainter(
    text: TextSpan(text: label, style: _labelStyle()),
    textDirection: Directionality.of(context),
    textScaler: scaler,
    maxLines: 1,
  )..layout();
  final text = painter.width.ceilToDouble() + _textSlack;
  painter.dispose();
  final iconWidth = icon == null ? 0.0 : scaler.scale(_iconSize) + _iconGap;
  return _pad + iconWidth + text + _pad;
}

TextStyle _labelStyle() => GoogleFonts.sourceSans3(
  fontSize: threadChipLabel,
  height: 1,
  color: albumInk,
);
