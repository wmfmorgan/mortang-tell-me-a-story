import 'package:flutter/material.dart';

class JumpToYearButton extends StatelessWidget {
  const JumpToYearButton({super.key, required this.focusNode, this.onPressed});

  final FocusNode focusNode;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return const SizedBox(width: 44, height: 44);
  }
}
