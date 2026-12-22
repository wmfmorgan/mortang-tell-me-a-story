import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/album_theme.dart';
import 'family_thread_copy.dart';

class FilterDrawer extends StatefulWidget {
  const FilterDrawer({
    super.key,
    required this.child,
    required this.matched,
    required this.heightFactor,
    required this.onClose,
    required this.onClear,
  });

  final Widget child;
  final int matched;
  final double heightFactor;
  final VoidCallback onClose;
  final VoidCallback onClear;

  @override
  State<FilterDrawer> createState() => _FilterDrawerState();
}

class _FilterDrawerState extends State<FilterDrawer> {
  final FocusScopeNode _scope = FocusScopeNode(debugLabel: 'filter-drawer');

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _focusSheet());
  }

  void _focusSheet() {
    if (!mounted) return;
    _scope.requestFocus();
  }

  @override
  void dispose() {
    _scope.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): widget.onClose,
      },
      child: FocusScope(
        node: _scope,
        child: Stack(
          children: [
            _scrim(),
            Align(alignment: Alignment.bottomCenter, child: _sheet(context)),
          ],
        ),
      ),
    );
  }

  Widget _scrim() {
    return Positioned.fill(
      child: ExcludeSemantics(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onClose,
          child: const ColoredBox(color: albumModalScrim),
        ),
      ),
    );
  }

  Widget _sheet(BuildContext context) {
    final height = MediaQuery.sizeOf(context).height * widget.heightFactor;
    return Material(
      color: albumParchment,
      child: SizedBox(
        height: height,
        width: double.infinity,
        child: Column(
          children: [
            Expanded(child: widget.child),
            _footer(),
          ],
        ),
      ),
    );
  }

  Widget _footer() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      child: Row(
        children: [
          Flexible(child: _clearButton()),
          const SizedBox(width: 8),
          Flexible(child: _showButton()),
        ],
      ),
    );
  }

  Widget _clearButton() {
    return Align(
      alignment: Alignment.centerLeft,
      child: TextButton(
        onPressed: widget.onClear,
        style: TextButton.styleFrom(
          foregroundColor: albumTerracotta,
          minimumSize: const Size(44, 44),
        ),
        child: const Text(FamilyThreadCopy.clearFilters),
      ),
    );
  }

  Widget _showButton() {
    return Align(
      alignment: Alignment.centerRight,
      child: FilledButton(
        onPressed: widget.onClose,
        style: FilledButton.styleFrom(
          backgroundColor: albumTerracotta,
          foregroundColor: albumWhite,
          minimumSize: const Size(44, 44),
          shape: const StadiumBorder(),
        ),
        child: Text(FamilyThreadCopy.showStories(widget.matched)),
      ),
    );
  }
}
