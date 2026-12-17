part of 'view.dart';

/// What the pointer started on a row, from down to up.
class _PointerState {
  String? downId;
  Offset downAt = Offset.zero;
  PointerDeviceKind kind = PointerDeviceKind.mouse;
  int buttons = 0;
  bool deferSelect = false;
  bool onSlot = false;
  bool moved = false;
  bool dragging = false;
  bool longPressed = false;
  Timer? longPress;
  String? lastClickId;
  DateTime lastClick = DateTime(0);

  /// Touch selection: taps add or remove rows instead of opening them.
  bool selecting = false;

  bool get isTouch => switch (kind) {
    PointerDeviceKind.touch ||
    PointerDeviceKind.stylus ||
    PointerDeviceKind.invertedStylus => true,
    _ => false,
  };

  void dispose() => longPress?.cancel();
}

/// Scrolls the tree while a drag hovers near its top or bottom edge.
class _EdgeScroll {
  Timer? _timer;
  double _speed = 0;

  void update(double speed, ScrollController scroll, double rowHeight) {
    _speed = speed;
    if (speed == 0) {
      stop();
      return;
    }

    _timer ??= Timer.periodic(const Duration(milliseconds: 16), (_) {
      if (!scroll.hasClients || _speed == 0) {
        return;
      }
      final position = scroll.position;
      final next = position.pixels + _speed.clamp(-1, 1) * rowHeight * .6;
      scroll.jumpTo(next.clamp(0, position.maxScrollExtent).toDouble());
    });
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
    _speed = 0;
  }
}

extension on _FileTreeViewState {
  bool _hitsSlot(FileTreeNode node, Offset local, double width) {
    if (!node.isExpandable) {
      return false;
    }

    final rtl = Directionality.of(context) == TextDirection.rtl;
    final fromStart = switch (rtl) {
      true => width - local.dx,
      false => local.dx,
    };
    final start = _theme.slotStart(node.depth);
    return fromStart >= start - 4 && fromStart <= start + _theme.iconSize + 4;
  }

  void _pointerDown(FileTreeNode node, PointerDownEvent event, double width) {
    if (node.isDraft || _tree.edit?.node == node) {
      return;
    }

    if (!_focus.hasFocus) {
      _focus.requestFocus();
    }
    final pointer = _pointer
      ..downId = node.id
      ..downAt = event.position
      ..kind = event.kind
      ..buttons = event.buttons
      ..deferSelect = false
      ..moved = false
      ..longPressed = false
      ..onSlot = _hitsSlot(node, event.localPosition, width);
    pointer.longPress?.cancel();
    if (pointer.isTouch) {
      pointer.longPress = Timer(kLongPressTimeout, () => _onLongPress(node));
      return;
    }
    if (pointer.onSlot) {
      return;
    }
    if (event.buttons == kSecondaryMouseButton) {
      if (!_tree.isSelected(node.id)) {
        _tree.select(node.id);
      }
      return;
    }
    if (event.buttons != kPrimaryMouseButton) {
      return;
    }

    _clickSelect(node);
  }

  void _clickSelect(FileTreeNode node) {
    final shift = HardwareKeyboard.instance.isShiftPressed;
    final command = _commandHeld;
    if (shift) {
      _tree.select(node.id, extend: true, toggle: command);
      return;
    }
    if (command) {
      _tree.select(node.id, toggle: true);
      return;
    }
    if (!_tree.isSelected(node.id)) {
      _tree.select(node.id);
      return;
    }

    // A click on a selected row selects it alone on release, unless the
    // selection is dragged.
    _pointer.deferSelect = true;
    _tree.focus(node.id);
  }

  void _pointerMove(PointerMoveEvent event) {
    final pointer = _pointer;
    final slop = switch (pointer.isTouch) {
      true => kTouchSlop,
      false => 6.0,
    };
    if ((event.position - pointer.downAt).distance > slop) {
      pointer.moved = true;
      pointer.longPress?.cancel();
    }
  }

  void _pointerUp(FileTreeNode node, PointerUpEvent event) {
    final pointer = _pointer;
    pointer.longPress?.cancel();
    final sameRow = pointer.downId == node.id;
    pointer.downId = null;
    if (!sameRow || pointer.moved || pointer.dragging) {
      return;
    }

    if (pointer.isTouch) {
      if (!pointer.longPressed) {
        _tap(node);
      }
      return;
    }
    if (pointer.buttons == kSecondaryMouseButton) {
      widget.onContextMenu?.call(_tree.selectedEntries, event.position);
      return;
    }
    if (pointer.buttons != kPrimaryMouseButton) {
      return;
    }
    if (pointer.onSlot) {
      _toggleOrRetry(node);
      return;
    }

    _click(node);
  }

  void _toggleOrRetry(FileTreeNode node) {
    if (node.error != null) {
      unawaited(_tree.refresh(node.id));
      return;
    }

    unawaited(_tree.toggle(node));
  }

  void _click(FileTreeNode node) {
    final pointer = _pointer;
    if (pointer.deferSelect) {
      _tree.select(node.id);
    }

    final now = clock.now();
    final isDouble =
        pointer.lastClickId == node.id &&
        now.difference(pointer.lastClick) < kDoubleTapTimeout * 1.5;
    pointer
      ..lastClick = now
      ..lastClickId = switch (isDouble) {
        true => null,
        false => node.id,
      };
    final keys = HardwareKeyboard.instance;
    if (_commandHeld || keys.isShiftPressed) {
      return;
    }

    final opensNow = widget.openOnSingleClick && !node.isFolder;
    if (isDouble && node.isExpandable && !node.isFolder) {
      unawaited(_tree.toggle(node));
      return;
    }
    if (isDouble || opensNow) {
      _activate(node);
    }
  }

  void _tap(FileTreeNode node) {
    final pointer = _pointer;
    if (pointer.selecting) {
      _tree.select(node.id, toggle: true);
      if (_tree.selection.isEmpty) {
        pointer.selecting = false;
      }
      return;
    }

    _tree.select(node.id);
    if (_pointer.onSlot) {
      _toggleOrRetry(node);
      return;
    }
    _activate(node);
  }

  void _onLongPress(FileTreeNode node) {
    final pointer = _pointer;
    if (pointer.moved || pointer.downId != node.id) {
      return;
    }

    pointer.longPressed = true;
    unawaited(HapticFeedback.selectionClick());
    final wasSelecting = pointer.selecting;
    pointer.selecting = true;
    // Starting selection mode starts a new selection with this row.
    if (!wasSelecting) {
      _tree.select(node.id);
      return;
    }
    if (!_tree.isSelected(node.id)) {
      _tree.select(node.id, toggle: true);
    }
  }

  // ---------------------------------------------------------- drag & drop

  bool _canDrop(List<FileTreeEntry> entries, FileTreeNode folder) {
    if (entries.isEmpty || !folder.isFolder || folder.isDraft) {
      return false;
    }
    if (widget.canDrop case final custom?) {
      return custom(entries, folder.entry);
    }

    final ids = {for (final entry in entries) entry.id};
    for (FileTreeNode? up = folder; up != null; up = up.parent) {
      if (ids.contains(up.id)) {
        return false;
      }
    }
    final inside = {for (final child in folder.children) child.id};
    return !ids.every(inside.contains);
  }

  bool get _copyHeld {
    final keys = HardwareKeyboard.instance;
    return switch (_isApple) {
      true => keys.isAltPressed,
      false => keys.isControlPressed,
    };
  }

  void _drop(FileTreeDragData data, FileTreeNode folder) {
    widget.onDrop?.call(data.entries, folder.entry, copy: _copyHeld);
  }

  void _dragMoved(Offset global) {
    final box = context.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) {
      return;
    }

    final y = box.globalToLocal(global).dy;
    final edge = _rowHeight * 1.5;
    final bottomEdge = box.size.height - edge;
    final speed = switch (y) {
      _ when y < edge => -(edge - y) / edge,
      _ when y > bottomEdge => (y - bottomEdge) / edge,
      _ => 0.0,
    };
    _edge.update(speed, _scroll, _rowHeight);
  }

  void _dragEnded() {
    _pointer.dragging = false;
    _edge.stop();
  }
}
