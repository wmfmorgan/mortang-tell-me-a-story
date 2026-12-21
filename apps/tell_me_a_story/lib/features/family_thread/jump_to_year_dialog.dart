import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/theme/album_theme.dart';
import 'family_thread_copy.dart';

class JumpToYearDialog extends StatefulWidget {
  const JumpToYearDialog({
    super.key,
    required this.minYear,
    required this.maxYear,
    required this.resolveStoryId,
  });

  final int minYear;
  final int maxYear;
  final String? Function(int year) resolveStoryId;

  static RawDialogRoute<String> route({
    required int minYear,
    required int maxYear,
    required String? Function(int year) resolveStoryId,
  }) {
    return _JumpDialogRoute(
      barrierDismissible: true,
      barrierLabel: FamilyThreadCopy.jumpCancel,
      barrierColor: albumModalScrim,
      pageBuilder: (context, animation, secondaryAnimation) {
        return JumpToYearDialog(
          minYear: minYear,
          maxYear: maxYear,
          resolveStoryId: resolveStoryId,
        );
      },
    );
  }

  @override
  State<JumpToYearDialog> createState() => _JumpToYearDialogState();
}

class _JumpToYearDialogState extends State<JumpToYearDialog> {
  final _year = TextEditingController();
  String? _error;
  var _closing = false;

  @override
  void dispose() {
    _year.dispose();
    super.dispose();
  }

  void _cancel() => _pop<String?>(null);

  void _submit() {
    final parsed = int.tryParse(_year.text.trim());
    if (parsed == null) {
      setState(() => _error = FamilyThreadCopy.jumpInvalidYear);
      return;
    }
    final id = widget.resolveStoryId(parsed);
    if (id == null) {
      setState(() => _error = FamilyThreadCopy.noMatch);
      return;
    }
    _pop(id);
  }

  void _pop<T extends Object?>(T result) {
    if (_closing) return;
    _closing = true;
    FocusManager.instance.primaryFocus?.unfocus();
    Navigator.pop(context, result);
  }

  @override
  Widget build(BuildContext context) {
    return CallbackShortcuts(
      bindings: {const SingleActivator(LogicalKeyboardKey.escape): _cancel},
      child: Center(child: _shell()),
    );
  }

  Widget _shell() {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 320),
      child: DecoratedBox(
        key: const Key('jump-to-year-dialog'),
        decoration: BoxDecoration(
          color: albumParchment,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: albumModalBorder),
        ),
        child: Material(
          type: MaterialType.transparency,
          child: Padding(padding: const EdgeInsets.all(24), child: _body()),
        ),
      ),
    );
  }

  Widget _body() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          FamilyThreadCopy.jumpToYear,
          style: GoogleFonts.newsreader(
            color: albumInk,
            fontSize: 24,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 16),
        Text(FamilyThreadCopy.jumpYearLabel),
        CallbackShortcuts(
          bindings: {const SingleActivator(LogicalKeyboardKey.enter): _submit},
          child: TextField(
            controller: _year,
            autofocus: true,
            keyboardType: TextInputType.number,
            onSubmitted: (_) => _submit(),
          ),
        ),
        const SizedBox(height: 8),
        Text(FamilyThreadCopy.jumpYearRange(widget.minYear, widget.maxYear)),
        if (_error != null)
          Text(_error!, style: const TextStyle(color: albumTerracotta)),
        const SizedBox(height: 16),
        _actions(),
      ],
    );
  }

  Widget _actions() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        TextButton(
          onPressed: _cancel,
          child: const Text(FamilyThreadCopy.jumpCancel),
        ),
        FilledButton(
          onPressed: _submit,
          style: FilledButton.styleFrom(backgroundColor: albumTerracotta),
          child: const Text(FamilyThreadCopy.jumpGo),
        ),
      ],
    );
  }
}

class _JumpDialogRoute extends RawDialogRoute<String> {
  _JumpDialogRoute({
    required super.pageBuilder,
    super.barrierDismissible,
    super.barrierLabel,
    super.barrierColor,
  });

  @override
  bool didPop(String? result) {
    FocusManager.instance.primaryFocus?.unfocus();
    return super.didPop(result);
  }
}
