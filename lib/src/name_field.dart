import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'controller.dart';
import 'row.dart';

/// The field a row shows while its entry is being named: see
/// [FileTreeController.startRename] and [FileTreeController.startCreate].
///
/// Enter commits, Escape cancels, and leaving the field commits a usable
/// name or cancels. A name [FileTreeEdit.check] refuses shows its reason
/// and keeps the field open. [FileTreeRowContent] shows it by default; use
/// it in your own rows the same way.
class FileTreeNameField extends StatefulWidget {
  /// Creates the field for the row [details] describes, in [style].
  const FileTreeNameField(this.details, {super.key, required this.style});

  /// The row being edited.
  final FileTreeRowDetails details;

  /// The text style of the name.
  final TextStyle style;

  @override
  State<FileTreeNameField> createState() => _FileTreeNameFieldState();
}

class _FileTreeNameFieldState extends State<FileTreeNameField> {
  final _text = TextEditingController();
  final _focus = FocusNode();
  FileTreeEdit? _edit;
  FocusNode? _tree;
  String? _problem;
  TextSelection _startSelection = const TextSelection.collapsed(offset: 0);
  bool _focusedOnce = false;

  FileTreeController get _controller => widget.details.controller;

  @override
  void initState() {
    super.initState();
    final edit = _controller.edit;
    _edit = edit;
    final name = edit?.initialName ?? '';
    final dot = name.lastIndexOf('.');
    final selectBaseName = !widget.details.node.isFolder && dot > 0;
    _startSelection = TextSelection(
      baseOffset: 0,
      extentOffset: switch (selectBaseName) {
        true => dot,
        false => name.length,
      },
    );
    _text.value = TextEditingValue(text: name, selection: _startSelection);
    _focus.addListener(_onFocus);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _focus.requestFocus();
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _tree = Focus.maybeOf(context);
  }

  @override
  void dispose() {
    _focus.removeListener(_onFocus);
    _focus.dispose();
    _text.dispose();
    super.dispose();
  }

  bool get _stillEditing => _edit != null && _controller.edit == _edit;

  void _onFocus() {
    if (_focus.hasFocus && !_focusedOnce) {
      _focusedOnce = true;
      // Desktop text fields select everything when focused; keep the
      // name without its extension selected instead.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _text.selection = _startSelection;
        }
      });
      return;
    }
    if (_focus.hasFocus || !_stillEditing) {
      return;
    }

    if (_controller.commitEdit(_text.text) != null) {
      _controller.cancelEdit();
    }
  }

  void _submit() {
    if (!_stillEditing) {
      return;
    }

    final problem = _controller.commitEdit(_text.text);
    if (problem != null) {
      setState(() => _problem = problem);
      _focus.requestFocus();
      return;
    }

    _tree?.requestFocus();
  }

  void _cancel() {
    _controller.cancelEdit();
    _tree?.requestFocus();
  }

  void _changed(String text) {
    final problem = _edit?.check(text);
    if (problem != _problem) {
      setState(() => _problem = problem);
    }
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    final isEscape =
        event is KeyDownEvent && event.logicalKey == LogicalKeyboardKey.escape;
    if (!isEscape) {
      return KeyEventResult.ignored;
    }

    _cancel();
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final theme = widget.details.theme;
    final problem = _problem;
    final outline = switch (problem) {
      null => theme.focus,
      _ => theme.error,
    };

    return Row(
      children: [
        Expanded(
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: theme.background,
              border: Border.all(color: outline),
              borderRadius: BorderRadius.circular(3),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 1),
              child: Focus(
                onKeyEvent: _onKey,
                child: EditableText(
                  controller: _text,
                  focusNode: _focus,
                  style: widget.style,
                  cursorColor: theme.focus,
                  backgroundCursorColor: theme.muted,
                  selectionColor: theme.selection,
                  maxLines: 1,
                  onChanged: _changed,
                  // Keeps focus on Enter, so a refused name stays editable.
                  onEditingComplete: () {},
                  onSubmitted: (_) => _submit(),
                ),
              ),
            ),
          ),
        ),
        if (problem != null)
          Flexible(
            child: Padding(
              padding: const EdgeInsetsDirectional.only(start: 6),
              child: Text(
                problem,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textStyle.copyWith(color: theme.error),
              ),
            ),
          ),
      ],
    );
  }
}
