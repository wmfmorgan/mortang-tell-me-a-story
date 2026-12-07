import 'package:flutter/material.dart';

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
  Widget build(BuildContext context) => const SizedBox.shrink();
}
