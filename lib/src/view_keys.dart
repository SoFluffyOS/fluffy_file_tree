part of 'view.dart';

/// The letters typed to jump to a row by name.
class _TypeToFind {
  static const _pause = Duration(seconds: 1);

  String _typed = '';
  DateTime _at = DateTime(0);

  bool get isTyping =>
      _typed.isNotEmpty && clock.now().difference(_at) < _pause;

  /// Adds [character] and returns the text to look for, and whether it
  /// starts a new search.
  (String, bool) add(String character) {
    final now = clock.now();
    final fresh = now.difference(_at) > _pause;
    _typed = switch (fresh) {
      true => character.toLowerCase(),
      false => _typed + character.toLowerCase(),
    };
    _at = now;
    return (_typed, fresh || _typed.length == 1);
  }
}

extension on _FileTreeViewState {
  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    // Keys typed into a field inside a row belong to that field.
    final isKeyPress = event is KeyDownEvent || event is KeyRepeatEvent;
    if (!node.hasPrimaryFocus || !isKeyPress) {
      return KeyEventResult.ignored;
    }

    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.escape) {
      return _escape();
    }
    if (_tree.rows.isEmpty) {
      return KeyEventResult.ignored;
    }

    final handled =
        _moveKey(key) ||
        _openCloseKey(key) ||
        _actionKey(key) ||
        _typedKey(event.character);
    return switch (handled) {
      true => KeyEventResult.handled,
      false => KeyEventResult.ignored,
    };
  }

  KeyEventResult _escape() {
    if (_pointer.selecting || _tree.selection.isNotEmpty) {
      _pointer.selecting = false;
      _tree.clearSelection();
      return KeyEventResult.handled;
    }
    if (_tree.filter.isNotEmpty) {
      _tree.filter = '';
      return KeyEventResult.handled;
    }

    return KeyEventResult.ignored;
  }

  int get _focusedRow => _tree.focusedNode?.row ?? -1;

  void _moveTo(int index) {
    final rows = _tree.rows;
    final target = index.clamp(0, rows.length - 1);
    final id = rows[target].id;
    if (HardwareKeyboard.instance.isShiftPressed) {
      _tree.select(id, extend: true);
    } else if (_commandHeld) {
      _tree.focus(id);
    } else {
      _tree.select(id);
    }
    _ensureVisible(target);
  }

  bool _moveKey(LogicalKeyboardKey key) {
    final current = _focusedRow;
    final page = math.max(1, (_viewport / _rowHeight).floor() - 1);
    int from(int step) => switch (current) {
      < 0 => 0,
      _ => current + step,
    };
    final target = switch (key) {
      LogicalKeyboardKey.arrowDown => from(1),
      LogicalKeyboardKey.arrowUp => from(-1),
      LogicalKeyboardKey.pageDown => from(page),
      LogicalKeyboardKey.pageUp => from(-page),
      LogicalKeyboardKey.home => 0,
      LogicalKeyboardKey.end => _tree.rows.length - 1,
      _ => null,
    };
    if (target == null) {
      return false;
    }

    _moveTo(target);
    return true;
  }

  bool _openCloseKey(LogicalKeyboardKey key) {
    final focused = _tree.focusedNode;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final isInward = switch (rtl) {
      true => key == LogicalKeyboardKey.arrowLeft,
      false => key == LogicalKeyboardKey.arrowRight,
    };
    final isOutward = switch (rtl) {
      true => key == LogicalKeyboardKey.arrowRight,
      false => key == LogicalKeyboardKey.arrowLeft,
    };
    if (focused == null || (!isInward && !isOutward)) {
      return isInward || isOutward;
    }

    final rows = _tree.rows;
    final row = focused.row;
    if (isInward && focused.isExpandable && !focused.isExpanded) {
      unawaited(_tree.expand(focused));
      return true;
    }
    if (isInward) {
      final hasChildRow =
          row + 1 < rows.length && rows[row + 1].depth > focused.depth;
      if (hasChildRow) {
        _moveTo(row + 1);
      }
      return true;
    }
    if (focused.isExpandable && focused.isExpanded) {
      _tree.collapse(focused);
      return true;
    }
    if (focused.parent case final parent? when parent.row >= 0) {
      _moveTo(parent.row);
    }
    return true;
  }

  bool _actionKey(LogicalKeyboardKey key) {
    final focused = _tree.focusedNode;
    final keys = HardwareKeyboard.instance;
    final isEnter =
        key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter;
    final isMenu =
        key == LogicalKeyboardKey.contextMenu ||
        (keys.isShiftPressed && key == LogicalKeyboardKey.f10);

    if (isEnter) {
      if (focused != null) {
        _activate(focused);
      }
      return true;
    }
    if (_commandHeld && key == LogicalKeyboardKey.keyA) {
      _tree.selectAll();
      return true;
    }
    if (key == LogicalKeyboardKey.space && !_typed.isTyping) {
      final id = focused?.id ?? _tree.rows.first.id;
      _tree.select(id, toggle: _commandHeld || _pointer.selecting);
      return true;
    }
    if (isMenu) {
      _openMenuFromKeyboard(focused);
      return true;
    }

    return false;
  }

  void _openMenuFromKeyboard(FileTreeNode? focused) {
    final menu = widget.onContextMenu;
    if (focused == null || focused.row < 0 || menu == null) {
      return;
    }

    if (!_tree.isSelected(focused.id)) {
      _tree.select(focused.id);
    }
    final box = context.findRenderObject() as RenderBox?;
    final y = (focused.row + 1) * _rowHeight - _scroll.offset;
    final at = box?.localToGlobal(Offset(24, y)) ?? Offset.zero;
    menu(_tree.selectedEntries, at);
  }

  bool _typedKey(String? character) {
    final keys = HardwareKeyboard.instance;
    if (character == null || character.isEmpty) {
      return false;
    }
    if (_commandHeld || keys.isAltPressed) {
      return false;
    }
    final code = character.codeUnitAt(0);
    if (code < 0x20 || code == 0x7f) {
      return false;
    }

    final focused = _tree.focusedNode;
    if (character == '*') {
      final node = switch (focused) {
        FileTreeNode(isExpandable: true) => focused,
        _ => focused?.parent,
      };
      if (node != null) {
        unawaited(_tree.expandChildren(node));
      }
      return true;
    }

    _findTyped(character);
    return true;
  }

  void _findTyped(String character) {
    final (text, fresh) = _typed.add(character);
    final rows = _tree.rows;
    final current = _focusedRow;
    // A new search starts after the focused row; typing more refines the
    // current match before moving on.
    final start = switch ((current, fresh)) {
      (< 0, _) => 0,
      (_, true) => current + 1,
      _ => current,
    };
    for (var step = 0; step < rows.length; step++) {
      final index = (start + step) % rows.length;
      final row = rows[index];
      if (!row.isDraft && row.name.toLowerCase().startsWith(text)) {
        _tree.select(row.id);
        _ensureVisible(index);
        return;
      }
    }
  }
}
