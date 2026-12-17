import 'dart:async';
import 'dart:math' as math;

import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'controller.dart';
import 'drag.dart';
import 'entry.dart';
import 'icons.dart';
import 'row.dart';
import 'sticky.dart';
import 'theme.dart';

/// Called to open a file, or a folder the app handles itself.
typedef FileTreeOpenCallback = void Function(FileTreeEntry entry);

/// Called for a context menu on [entries] at [position], in global
/// coordinates.
typedef FileTreeMenuCallback =
    void Function(List<FileTreeEntry> entries, Offset position);

/// Called when [entries] are dropped into [folder]. [copy] is true when the
/// user held the copy modifier (Ctrl, or Option on macOS).
typedef FileTreeDropCallback =
    void Function(
      List<FileTreeEntry> entries,
      FileTreeEntry folder, {
      required bool copy,
    });

/// Decides whether [entries] may drop into [folder].
typedef FileTreeCanDrop =
    bool Function(List<FileTreeEntry> entries, FileTreeEntry folder);

/// Builds a row from its default [content], to wrap or replace it.
typedef FileTreeRowBuilder =
    Widget Function(BuildContext context, FileTreeNode node, Widget content);

/// Builds the widget at the end of a row, or null for none.
typedef FileTreeTrailingBuilder =
    Widget? Function(BuildContext context, FileTreeNode node);

/// Shows a [FileTreeController]'s rows and turns input into changes to it.
///
/// Only rows on screen are built. The tree takes keyboard focus as one
/// widget and moves a focused row; see the package README for the keys.
class FileTreeView extends StatefulWidget {
  /// Creates a view of [controller].
  const FileTreeView({
    super.key,
    required this.controller,
    this.onOpen,
    this.onContextMenu,
    this.onDrop,
    this.canDrop,
    this.rowBuilder,
    this.trailingBuilder,
    this.openOnSingleClick = false,
    this.focusNode,
    this.autofocus = false,
    this.scrollController,
    this.semanticLabel = 'Files',
    this.emptyBuilder,
    this.errorBuilder,
  });

  /// The tree to show.
  final FileTreeController controller;

  /// Opens a file: on Enter, a double-click, or a tap with touch.
  /// Folders open and close in the tree instead.
  final FileTreeOpenCallback? onOpen;

  /// Shows a menu for the selection, on a right-click or the menu key.
  final FileTreeMenuCallback? onContextMenu;

  /// Applies a drop of rows into a folder. Null turns dragging off.
  final FileTreeDropCallback? onDrop;

  /// Decides whether rows may drop into a folder. By default a folder takes
  /// anything except itself, its own folders above, and rows already in it.
  final FileTreeCanDrop? canDrop;

  /// Wraps or replaces each row's default content.
  final FileTreeRowBuilder? rowBuilder;

  /// Adds a widget at the end of rows.
  final FileTreeTrailingBuilder? trailingBuilder;

  /// Whether one click opens a file, rather than a double-click.
  final bool openOnSingleClick;

  /// The tree's focus node. One is made if null.
  final FocusNode? focusNode;

  /// Whether the tree takes focus when first shown.
  final bool autofocus;

  /// The vertical scroll controller. One is made if null.
  final ScrollController? scrollController;

  /// What screen readers call the tree.
  final String semanticLabel;

  /// Shown when the root folder is empty.
  final WidgetBuilder? emptyBuilder;

  /// Shown when the root folder cannot be listed. By default a message
  /// with Try again.
  final Widget Function(BuildContext context, Object error)? errorBuilder;

  @override
  State<FileTreeView> createState() => _FileTreeViewState();
}

class _FileTreeViewState extends State<FileTreeView> {
  FocusNode? _ownFocus;
  ScrollController? _ownScroll;
  StreamSubscription<String>? _reveals;

  FocusNode get _focus => widget.focusNode ?? (_ownFocus ??= FocusNode());
  ScrollController get _scroll =>
      widget.scrollController ?? (_ownScroll ??= ScrollController());
  FileTreeController get _tree => widget.controller;

  late FileTreeThemeData _theme;
  double _rowHeight = 24;
  double _viewport = 0;
  bool _hasFocus = false;

  // Pointer state.
  String? _downId;
  Offset _downAt = Offset.zero;
  PointerDeviceKind _downKind = PointerDeviceKind.mouse;
  int _downButtons = 0;
  bool _deferSelect = false;
  bool _onChevron = false;
  bool _moved = false;
  bool _dragging = false;
  bool _longPressed = false;
  Timer? _longPress;
  String? _lastClickId;
  DateTime _lastClick = DateTime(0);

  /// Touch selection: taps toggle rows instead of opening them.
  bool _selecting = false;

  // Typing to find.
  String _typed = '';
  DateTime _typedAt = DateTime(0);

  // Dragging near an edge.
  Timer? _edgeScroll;
  double _edgeSpeed = 0;

  @override
  void initState() {
    super.initState();
    _focus.addListener(_onFocus);
    _reveals = _tree.revealRequests.listen(_reveal);
  }

  @override
  void didUpdateWidget(FileTreeView old) {
    super.didUpdateWidget(old);
    if (old.focusNode != widget.focusNode) {
      (old.focusNode ?? _ownFocus)?.removeListener(_onFocus);
      _focus.addListener(_onFocus);
    }
    if (old.controller != widget.controller) {
      unawaited(_reveals?.cancel());
      _reveals = _tree.revealRequests.listen(_reveal);
    }
  }

  @override
  void dispose() {
    _focus.removeListener(_onFocus);
    _ownFocus?.dispose();
    _ownScroll?.dispose();
    unawaited(_reveals?.cancel());
    _longPress?.cancel();
    _edgeScroll?.cancel();
    super.dispose();
  }

  void _onFocus() {
    if (_hasFocus == _focus.hasFocus) return;
    setState(() => _hasFocus = _focus.hasFocus);
  }

  // ------------------------------------------------------------- scrolling

  int get _pinnedLimit => _theme.stickyFolders;

  void _reveal(String id) {
    final node = _tree.nodeOf(id);
    if (node == null || node.row < 0) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _ensureVisible(node.row);
    });
  }

  void _ensureVisible(int index) {
    if (!_scroll.hasClients || index < 0) return;
    final position = _scroll.position;
    final rows = _tree.rows;
    final top = index * _rowHeight;
    final bottom = top + _rowHeight;
    // Folders pinned above can cover the row, at most one per level.
    final base = rows.isEmpty ? 0 : rows.first.depth;
    final covered =
        math.min(rows[index].depth - base, _pinnedLimit).clamp(0, 1 << 20) *
        _rowHeight;
    // The list may not have laid out rows added this frame yet, so the
    // furthest offset comes from the rows themselves.
    final furthest = math.max(
      0.0,
      rows.length * _rowHeight - position.viewportDimension,
    );
    if (top - covered < position.pixels) {
      _scroll.jumpTo((top - covered).clamp(0, furthest).toDouble());
    } else if (bottom > position.pixels + position.viewportDimension) {
      _scroll.jumpTo(
        (bottom - position.viewportDimension).clamp(0, furthest).toDouble(),
      );
    }
  }

  // -------------------------------------------------------------- keyboard

  bool get _isApple => switch (defaultTargetPlatform) {
    TargetPlatform.macOS || TargetPlatform.iOS => true,
    _ => false,
  };

  bool get _commandHeld {
    final keys = HardwareKeyboard.instance;
    return _isApple ? keys.isMetaPressed : keys.isControlPressed;
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final rows = _tree.rows;
    final key = event.logicalKey;
    final shift = HardwareKeyboard.instance.isShiftPressed;
    final command = _commandHeld;
    final focusedNode = _tree.focusedId == null
        ? null
        : _tree.nodeOf(_tree.focusedId!);
    final current = focusedNode?.row ?? -1;

    if (key == LogicalKeyboardKey.escape) {
      if (_selecting || _tree.selection.isNotEmpty) {
        _selecting = false;
        _tree.clearSelection();
        return KeyEventResult.handled;
      }
      if (_tree.filter.isNotEmpty) {
        _tree.filter = '';
        return KeyEventResult.handled;
      }
      return KeyEventResult.ignored;
    }
    if (rows.isEmpty) return KeyEventResult.ignored;

    void moveTo(int index) {
      final target = index.clamp(0, rows.length - 1);
      final id = rows[target].id;
      if (shift) {
        _tree.select(id, extend: true);
      } else if (command) {
        _tree.focus(id);
      } else {
        _tree.select(id);
      }
      _ensureVisible(target);
    }

    final page = math.max(1, (_viewport / _rowHeight).floor() - 1);
    if (key == LogicalKeyboardKey.arrowDown) {
      moveTo(current < 0 ? 0 : current + 1);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowUp) {
      moveTo(current < 0 ? 0 : current - 1);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.pageDown) {
      moveTo(current < 0 ? 0 : current + page);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.pageUp) {
      moveTo(current < 0 ? 0 : current - page);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.home) {
      moveTo(0);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.end) {
      moveTo(rows.length - 1);
      return KeyEventResult.handled;
    }

    final rtl = Directionality.of(context) == TextDirection.rtl;
    final inward = rtl
        ? LogicalKeyboardKey.arrowLeft
        : LogicalKeyboardKey.arrowRight;
    final outward = rtl
        ? LogicalKeyboardKey.arrowRight
        : LogicalKeyboardKey.arrowLeft;
    if (key == inward && focusedNode != null) {
      if (focusedNode.isFolder && !focusedNode.isExpanded) {
        unawaited(_tree.expand(focusedNode));
      } else if (current + 1 < rows.length &&
          rows[current + 1].depth > focusedNode.depth) {
        moveTo(current + 1);
      }
      return KeyEventResult.handled;
    }
    if (key == outward && focusedNode != null) {
      if (focusedNode.isFolder && focusedNode.isExpanded) {
        _tree.collapse(focusedNode);
      } else if (focusedNode.parent case final parent? when parent.row >= 0) {
        moveTo(parent.row);
      }
      return KeyEventResult.handled;
    }

    if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter) {
      if (focusedNode != null) _activate(focusedNode);
      return KeyEventResult.handled;
    }
    if (command && key == LogicalKeyboardKey.keyA) {
      _tree.selectAll();
      return KeyEventResult.handled;
    }
    final typing =
        clock.now().difference(_typedAt) < const Duration(seconds: 1) &&
        _typed.isNotEmpty;
    if (key == LogicalKeyboardKey.space && !typing) {
      final id = focusedNode?.id ?? rows.first.id;
      _tree.select(id, toggle: command || _selecting);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.contextMenu ||
        (shift && key == LogicalKeyboardKey.f10)) {
      final row = focusedNode?.row ?? -1;
      if (row >= 0 && widget.onContextMenu != null) {
        if (!_tree.isSelected(focusedNode!.id)) _tree.select(focusedNode.id);
        final box = context.findRenderObject() as RenderBox?;
        final y = row * _rowHeight - _scroll.offset + _rowHeight;
        final at = box?.localToGlobal(Offset(24, y)) ?? Offset.zero;
        widget.onContextMenu!(_tree.selectedEntries, at);
      }
      return KeyEventResult.handled;
    }
    final character = event.character;
    final alt = HardwareKeyboard.instance.isAltPressed;
    if (character == '*' && !command && !alt) {
      final folder = focusedNode == null
          ? null
          : focusedNode.isFolder
          ? focusedNode
          : focusedNode.parent;
      if (folder != null) unawaited(_tree.expandChildren(folder));
      return KeyEventResult.handled;
    }
    if (character != null &&
        character.isNotEmpty &&
        !command &&
        !alt &&
        character.codeUnitAt(0) >= 0x20 &&
        character.codeUnitAt(0) != 0x7f) {
      _typeToFind(character, current);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  void _typeToFind(String character, int current) {
    final now = clock.now();
    final fresh = now.difference(_typedAt) > const Duration(seconds: 1);
    _typed = fresh ? character.toLowerCase() : _typed + character.toLowerCase();
    _typedAt = now;
    final rows = _tree.rows;
    // A new search starts after the focused row; typing more refines the
    // current match before moving on.
    final start = current < 0
        ? 0
        : (fresh || _typed.length == 1 ? current + 1 : current);
    for (var step = 0; step < rows.length; step++) {
      final index = (start + step) % rows.length;
      if (rows[index].name.toLowerCase().startsWith(_typed)) {
        _tree.select(rows[index].id);
        _ensureVisible(index);
        return;
      }
    }
  }

  // --------------------------------------------------------------- pointer

  void _activate(FileTreeNode node) {
    if (node.isFolder) {
      if (node.error != null) {
        unawaited(_tree.refresh(node.id));
        return;
      }
      unawaited(_tree.toggle(node));
      return;
    }
    widget.onOpen?.call(node.entry);
  }

  bool _hitsChevron(FileTreeNode node, Offset local, double width) {
    if (!node.isFolder) return false;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final fromStart = rtl ? width - local.dx : local.dx;
    final start = chevronStart(_theme, node.depth);
    return fromStart >= start - 4 && fromStart <= start + _theme.iconSize + 4;
  }

  bool get _touch =>
      _downKind == PointerDeviceKind.touch ||
      _downKind == PointerDeviceKind.stylus ||
      _downKind == PointerDeviceKind.invertedStylus;

  void _pointerDown(FileTreeNode node, PointerDownEvent event, double width) {
    if (!_focus.hasFocus) _focus.requestFocus();
    _downId = node.id;
    _downAt = event.position;
    _downKind = event.kind;
    _downButtons = event.buttons;
    _deferSelect = false;
    _moved = false;
    _longPressed = false;
    _onChevron = _hitsChevron(node, event.localPosition, width);
    _longPress?.cancel();
    if (_touch) {
      _longPress = Timer(kLongPressTimeout, () => _onLongPress(node));
      return;
    }
    if (_onChevron) return;
    if (event.buttons == kSecondaryMouseButton) {
      if (!_tree.isSelected(node.id)) _tree.select(node.id);
      return;
    }
    if (event.buttons != kPrimaryMouseButton) return;
    final shift = HardwareKeyboard.instance.isShiftPressed;
    final command = _commandHeld;
    if (shift) {
      _tree.select(node.id, extend: true, toggle: command);
    } else if (command) {
      _tree.select(node.id, toggle: true);
    } else if (!_tree.isSelected(node.id)) {
      _tree.select(node.id);
    } else {
      // A click on a selected row selects it alone on release, unless the
      // selection is dragged.
      _deferSelect = true;
      _tree.focus(node.id);
    }
  }

  void _pointerMove(PointerMoveEvent event) {
    final slop = _touch ? kTouchSlop : 6.0;
    if ((event.position - _downAt).distance > slop) {
      _moved = true;
      _longPress?.cancel();
    }
  }

  void _pointerUp(FileTreeNode node, PointerUpEvent event) {
    _longPress?.cancel();
    if (_downId != node.id || _moved || _dragging) {
      _downId = null;
      return;
    }
    _downId = null;
    if (_touch) {
      if (_longPressed) return;
      _tap(node);
      return;
    }
    if (_downButtons == kSecondaryMouseButton) {
      widget.onContextMenu?.call(_tree.selectedEntries, event.position);
      return;
    }
    if (_downButtons != kPrimaryMouseButton) return;
    if (_onChevron) {
      _activate(node);
      return;
    }
    if (_deferSelect) _tree.select(node.id);
    final now = clock.now();
    final second =
        _lastClickId == node.id &&
        now.difference(_lastClick) < kDoubleTapTimeout * 1.5;
    _lastClick = now;
    _lastClickId = second ? null : node.id;
    final command = _commandHeld || HardwareKeyboard.instance.isShiftPressed;
    if (command) return;
    if (second || (widget.openOnSingleClick && !node.isFolder)) {
      _activate(node);
    }
  }

  void _tap(FileTreeNode node) {
    if (_selecting) {
      _tree.select(node.id, toggle: true);
      if (_tree.selection.isEmpty) setState(() => _selecting = false);
      return;
    }
    _tree.select(node.id);
    _activate(node);
  }

  void _onLongPress(FileTreeNode node) {
    if (_moved || _downId != node.id) return;
    _longPressed = true;
    unawaited(HapticFeedback.selectionClick());
    final wasSelecting = _selecting;
    setState(() => _selecting = true);
    // Starting selection mode starts a new selection with this row.
    if (!wasSelecting) {
      _tree.select(node.id);
    } else if (!_tree.isSelected(node.id)) {
      _tree.select(node.id, toggle: true);
    }
  }

  // ---------------------------------------------------------- drag & drop

  bool _canDrop(List<FileTreeEntry> entries, FileTreeNode folder) {
    if (entries.isEmpty || !folder.isFolder) return false;
    final custom = widget.canDrop;
    if (custom != null) return custom(entries, folder.entry);
    final ids = {for (final entry in entries) entry.id};
    for (FileTreeNode? up = folder; up != null; up = up.parent) {
      if (ids.contains(up.id)) return false;
    }
    final inside = {for (final child in folder.children) child.id};
    return !ids.every(inside.contains);
  }

  bool get _copyHeld {
    final keys = HardwareKeyboard.instance;
    return _isApple ? keys.isAltPressed : keys.isControlPressed;
  }

  void _drop(FileTreeDragData data, FileTreeNode folder) {
    widget.onDrop?.call(data.entries, folder.entry, copy: _copyHeld);
  }

  void _dragMoved(Offset global) {
    final box = context.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return;
    final local = box.globalToLocal(global);
    final edge = _rowHeight * 1.5;
    _edgeSpeed = local.dy < edge
        ? -(edge - local.dy) / edge
        : local.dy > box.size.height - edge
        ? (local.dy - (box.size.height - edge)) / edge
        : 0;
    if (_edgeSpeed == 0) {
      _edgeScroll?.cancel();
      _edgeScroll = null;
      return;
    }
    _edgeScroll ??= Timer.periodic(const Duration(milliseconds: 16), (_) {
      if (!_scroll.hasClients || _edgeSpeed == 0) return;
      final position = _scroll.position;
      _scroll.jumpTo(
        (position.pixels + _edgeSpeed.clamp(-1, 1) * _rowHeight * .6)
            .clamp(0, position.maxScrollExtent)
            .toDouble(),
      );
    });
  }

  void _dragEnded() {
    _dragging = false;
    _edgeScroll?.cancel();
    _edgeScroll = null;
    _edgeSpeed = 0;
  }

  // ----------------------------------------------------------------- build

  @override
  Widget build(BuildContext context) {
    _theme = FileTreeTheme.of(context);
    final scaler = MediaQuery.textScalerOf(context);
    final fontSize = _theme.textStyle?.fontSize ?? 13;
    _rowHeight =
        _theme.rowHeight! + math.max(0, scaler.scale(fontSize) - fontSize);
    return Semantics(
      label: widget.semanticLabel,
      container: true,
      explicitChildNodes: true,
      child: Focus(
        focusNode: _focus,
        autofocus: widget.autofocus,
        onKeyEvent: _onKey,
        child: LayoutBuilder(
          builder: (context, box) {
            _viewport = box.maxHeight;
            return ListenableBuilder(
              listenable: _tree,
              builder: (context, _) => _content(context, box),
            );
          },
        ),
      ),
    );
  }

  Widget _content(BuildContext context, BoxConstraints box) {
    final rows = _tree.rows;
    final root = _tree.root;
    if (rows.isEmpty) {
      if (root.error case final error?) {
        return widget.errorBuilder?.call(context, error) ?? _rootError();
      }
      if (root.isLoaded) {
        return widget.emptyBuilder?.call(context) ?? const SizedBox.expand();
      }
      return const SizedBox.expand();
    }
    Widget list = ListView.builder(
      controller: _scroll,
      itemExtent: _rowHeight,
      itemCount: rows.length,
      findChildIndexCallback: (key) {
        final id = (key as ValueKey<String>).value;
        final row = _tree.nodeOf(id)?.row ?? -1;
        return row < 0 ? null : row;
      },
      itemBuilder: (context, index) => _row(rows[index], box.maxWidth),
    );
    if (_theme.stickyFolders > 0) {
      list = Stack(
        children: [
          Positioned.fill(child: list),
          Positioned.fill(
            child: ListenableBuilder(
              listenable: _scroll,
              builder: (context, _) => _sticky(box.maxWidth),
            ),
          ),
        ],
      );
    }
    if (widget.onDrop != null) {
      // Dropping below the rows puts items in the root folder.
      final rows = list;
      list = DragTarget<FileTreeDragData>(
        onWillAcceptWithDetails: (details) =>
            !_tree.showRoot && _canDrop(details.data.entries, root),
        onAcceptWithDetails: (details) => _drop(details.data, root),
        onMove: (details) => _dragMoved(details.offset),
        builder: (context, _, _) => rows,
      );
    }
    return list;
  }

  Widget _rootError() {
    final style = _theme.textStyle!.copyWith(color: _theme.muted);
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text("Couldn't open this folder", style: style),
          const SizedBox(height: 8),
          GestureDetector(
            onTap: () => unawaited(_tree.refresh()),
            child: Text(
              'Try again',
              style: _theme.textStyle!.copyWith(
                color: _theme.focus,
                decoration: TextDecoration.underline,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _sticky(double width) {
    if (!_scroll.hasClients) return const SizedBox.shrink();
    final pinned = stickyFolders(
      _tree.rows,
      offset: _scroll.offset,
      rowHeight: _rowHeight,
      viewport: _viewport,
      limit: _pinnedLimit,
    );
    if (pinned.isEmpty) return const SizedBox.shrink();
    final bottom = pinned.last.top + _rowHeight;
    return Stack(
      children: [
        Positioned(
          left: 0,
          right: 0,
          top: 0,
          height: math.max(0, bottom),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: _theme.background,
              boxShadow: const [
                BoxShadow(
                  color: Color(0x22000000),
                  blurRadius: 4,
                  offset: Offset(0, 1),
                ),
              ],
            ),
          ),
        ),
        for (final folder in pinned.reversed)
          Positioned(
            left: 0,
            right: 0,
            top: folder.top,
            height: _rowHeight,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                _tree.select(folder.node.id);
                _scroll.jumpTo(
                  (folder.node.row * _rowHeight -
                          folder.node.depth.clamp(0, _pinnedLimit) * _rowHeight)
                      .clamp(0, _scroll.position.maxScrollExtent)
                      .toDouble(),
                );
              },
              child: ColoredBox(
                color: _theme.background!,
                child: FileTreeRowContent(
                  node: folder.node,
                  theme: _theme,
                  height: _rowHeight,
                  selected: _tree.isSelected(folder.node.id),
                  treeFocused: _hasFocus,
                  filter: _tree.filter,
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _row(FileTreeNode node, double width) =>
      _TreeRow(key: ValueKey(node.id), node: node, state: this, width: width);

  String _semanticLabel(FileTreeNode node) {
    final kind = node.isFolder ? 'folder' : 'file';
    final level =
        node.depth - (_tree.rows.isEmpty ? 0 : _tree.rows.first.depth) + 1;
    final error = node.error == null ? '' : ", couldn't open";
    return '${node.name}, $kind$error, level $level, '
        '${node.siblingIndex + 1} of ${node.siblingCount}';
  }
}

class _TreeRow extends StatefulWidget {
  const _TreeRow({
    super.key,
    required this.node,
    required this.state,
    required this.width,
  });

  final FileTreeNode node;
  final _FileTreeViewState state;
  final double width;

  @override
  State<_TreeRow> createState() => _TreeRowState();
}

class _TreeRowState extends State<_TreeRow> {
  static bool _selectedAt(FileTreeController tree, int row) =>
      row >= 0 && row < tree.rows.length && tree.isSelected(tree.rows[row].id);

  bool _hovered = false;
  bool _dropping = false;
  Timer? _openLater;

  @override
  void dispose() {
    _openLater?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final view = widget.state;
    final tree = view._tree;
    final node = widget.node;
    final theme = view._theme;
    final selected = tree.isSelected(node.id) && !_dropping;
    Widget content = FileTreeRowContent(
      node: node,
      theme: theme,
      height: view._rowHeight,
      selected: selected,
      focused: tree.focusedId == node.id,
      treeFocused: view._hasFocus,
      hovered: _hovered,
      dropping: _dropping,
      joinAbove: selected && _selectedAt(tree, node.row - 1),
      joinBelow: selected && _selectedAt(tree, node.row + 1),
      filter: tree.filter,
      trailing: view.widget.trailingBuilder?.call(context, node),
    );
    if (view.widget.rowBuilder case final build?) {
      content = build(context, node, content);
    }
    content = MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: (event) => view._pointerDown(node, event, widget.width),
        onPointerMove: view._pointerMove,
        onPointerUp: (event) => view._pointerUp(node, event),
        onPointerCancel: (_) => view._longPress?.cancel(),
        child: content,
      ),
    );
    // Dragging needs an Overlay for its feedback; without one, nothing
    // here can drag.
    if (view.widget.onDrop != null && Overlay.maybeOf(context) != null) {
      final data = FileTreeDragData(tree);
      final face = content;
      content = SlopDraggable<FileTreeDragData>(
        data: data,
        dragAnchorStrategy: pointerDragAnchorStrategy,
        feedbackOffset: const Offset(12, 8),
        onDragStarted: () {
          view._dragging = true;
          data.entries = tree.isSelected(node.id)
              ? tree.selectedEntries
              : [node.entry];
        },
        onDragEnd: (_) => view._dragEnded(),
        onDraggableCanceled: (_, _) => view._dragEnded(),
        feedback: Builder(
          builder: (context) => FileTreeDragFeedback(
            data: data,
            style: theme.textStyle!,
            background: theme.background!,
            icon: FolderIcon(color: theme.folderColor!, size: theme.iconSize),
          ),
        ),
        child: face,
      );
      if (node.isFolder) {
        final source = content;
        content = DragTarget<FileTreeDragData>(
          onWillAcceptWithDetails: (details) {
            final ok = view._canDrop(details.data.entries, node);
            if (ok && !node.isExpanded) {
              _openLater?.cancel();
              _openLater = Timer(const Duration(milliseconds: 700), () {
                if (mounted && _dropping) unawaited(tree.expand(node));
              });
            }
            if (ok != _dropping) setState(() => _dropping = ok);
            return ok;
          },
          onLeave: (_) {
            _openLater?.cancel();
            if (_dropping) setState(() => _dropping = false);
          },
          onMove: (details) => view._dragMoved(details.offset),
          onAcceptWithDetails: (details) {
            _openLater?.cancel();
            setState(() => _dropping = false);
            view._drop(details.data, node);
          },
          builder: (context, _, _) => source,
        );
      }
    }
    final expandable = node.isFolder;
    return Semantics(
      container: true,
      excludeSemantics: true,
      label: view._semanticLabel(node),
      selected: tree.isSelected(node.id),
      focused: tree.focusedId == node.id && view._hasFocus,
      expanded: expandable ? node.isExpanded : null,
      onTap: () {
        tree.select(node.id);
        view._activate(node);
      },
      onLongPress: () => tree.select(node.id, toggle: true),
      onExpand: expandable && !node.isExpanded
          ? () => unawaited(tree.expand(node))
          : null,
      onCollapse: expandable && node.isExpanded
          ? () => tree.collapse(node)
          : null,
      child: RepaintBoundary(child: content),
    );
  }
}
