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

part 'view_keys.dart';
part 'view_pointer.dart';
part 'view_row.dart';
part 'view_sticky.dart';

/// Called to open a file.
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

/// Builds a row's look from its [details]. Return [FileTreeRowContent] to
/// keep the default look with your own icon, name style or trailing
/// widget, or any widget of your own.
typedef FileTreeRowBuilder =
    Widget Function(BuildContext context, FileTreeRowDetails details);

/// Shows a [FileTreeController]'s rows and turns input into changes to it.
///
/// Only rows on screen are built. The tree takes keyboard focus as one
/// widget and moves a focused row; see the package README for the keys.
/// Every row, the default one or a [rowBuilder]'s, gets the same mouse,
/// touch, keyboard, drag and drop and screen reader behavior.
class FileTreeView extends StatefulWidget {
  /// Creates a view of [controller].
  const FileTreeView({
    super.key,
    required this.controller,
    this.rowBuilder,
    this.onOpen,
    this.onContextMenu,
    this.onDrop,
    this.canDrop,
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

  /// Builds each row's look. Defaults to [FileTreeRowContent].
  final FileTreeRowBuilder? rowBuilder;

  /// Opens a file: on Enter, a double-click, or a tap with touch.
  /// Folders open and close in the tree instead.
  final FileTreeOpenCallback? onOpen;

  /// Shows a menu for the selection, on a right-click or the menu key.
  final FileTreeMenuCallback? onContextMenu;

  /// Applies a drop of rows into a folder. Null turns dragging off.
  final FileTreeDropCallback? onDrop;

  /// Decides whether rows may drop into a folder. By default a folder takes
  /// anything except itself, the folders above it, and rows already in it.
  final FileTreeCanDrop? canDrop;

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
  StreamSubscription<FileTreeNode>? _reveals;

  FocusNode get _focus => widget.focusNode ?? (_ownFocus ??= FocusNode());
  ScrollController get _scroll =>
      widget.scrollController ?? (_ownScroll ??= ScrollController());
  FileTreeController get _tree => widget.controller;

  FileTreeThemeData _theme = const FileTreeThemeData();
  double _rowHeight = 24;
  double _viewport = 0;
  bool _hasFocus = false;
  final _pointer = _PointerState();
  final _typed = _TypeToFind();
  final _edge = _EdgeScroll();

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
    _pointer.dispose();
    _edge.stop();
    super.dispose();
  }

  void _onFocus() {
    if (_hasFocus == _focus.hasFocus) {
      return;
    }

    setState(() => _hasFocus = _focus.hasFocus);
  }

  bool get _isApple => switch (defaultTargetPlatform) {
    TargetPlatform.macOS || TargetPlatform.iOS => true,
    _ => false,
  };

  bool get _commandHeld {
    final keys = HardwareKeyboard.instance;
    return switch (_isApple) {
      true => keys.isMetaPressed,
      false => keys.isControlPressed,
    };
  }

  // ------------------------------------------------------------- scrolling

  void _reveal(FileTreeNode node) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && node.row >= 0) {
        _ensureVisible(node.row);
      }
    });
  }

  void _ensureVisible(int index) {
    final rows = _tree.rows;
    if (!_scroll.hasClients || index < 0 || index >= rows.length) {
      return;
    }

    final position = _scroll.position;
    final top = index * _rowHeight;
    final bottom = top + _rowHeight;
    // Folders pinned above can cover the row, at most one per level.
    final levels = rows[index].depth - rows.first.depth;
    final covered = levels.clamp(0, _theme.stickyFolders) * _rowHeight;
    // The list may not have laid out rows added this frame yet, so the
    // furthest offset comes from the rows themselves.
    final furthest = math.max(
      0.0,
      rows.length * _rowHeight - position.viewportDimension,
    );
    if (top - covered < position.pixels) {
      _scroll.jumpTo((top - covered).clamp(0, furthest).toDouble());
      return;
    }
    if (bottom > position.pixels + position.viewportDimension) {
      final target = bottom - position.viewportDimension;
      _scroll.jumpTo(target.clamp(0, furthest).toDouble());
    }
  }

  // ------------------------------------------------------------- activate

  void _activate(FileTreeNode node) {
    if (node.isDraft) {
      return;
    }
    if (node.isExpandable && node.error != null) {
      unawaited(_tree.refresh(node.id));
      return;
    }
    if (node.isFolder) {
      unawaited(_tree.toggle(node));
      return;
    }

    widget.onOpen?.call(node.entry);
  }

  // ----------------------------------------------------------------- build

  @override
  Widget build(BuildContext context) {
    _theme = FileTreeTheme.of(context);
    final scaler = MediaQuery.textScalerOf(context);
    final fontSize = _theme.textStyle.fontSize ?? 13;
    _rowHeight =
        _theme.rowHeight + math.max(0, scaler.scale(fontSize) - fontSize);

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
              builder: (context, _) => _content(context, box.maxWidth),
            );
          },
        ),
      ),
    );
  }

  Widget _content(BuildContext context, double width) {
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
        final row = switch (key) {
          ValueKey<String>(:final value) => _tree.nodeOf(value)?.row ?? -1,
          _ => -1,
        };
        return switch (row) {
          < 0 => null,
          _ => row,
        };
      },
      itemBuilder: (context, index) => _TreeRow(
        key: ValueKey(rows[index].id),
        node: rows[index],
        view: this,
        width: width,
      ),
    );
    if (_theme.stickyFolders > 0) {
      list = Stack(
        children: [
          Positioned.fill(child: list),
          Positioned.fill(child: _StickyFolders(view: this)),
        ],
      );
    }
    if (widget.onDrop != null) {
      list = _rootDropTarget(root, list);
    }

    return list;
  }

  /// Dropping below the rows puts items in the root folder.
  Widget _rootDropTarget(FileTreeNode root, Widget rows) =>
      DragTarget<FileTreeDragData>(
        onWillAcceptWithDetails: (details) =>
            !_tree.showRoot && _canDrop(details.data.entries, root),
        onAcceptWithDetails: (details) => _drop(details.data, root),
        onMove: (details) => _dragMoved(details.offset),
        builder: (context, _, _) => rows,
      );

  Widget _rootError() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            "Couldn't open this folder",
            style: _theme.textStyle.copyWith(color: _theme.muted),
          ),
          const SizedBox(height: 8),
          GestureDetector(
            onTap: () => unawaited(_tree.refresh()),
            child: Text(
              'Try again',
              style: _theme.textStyle.copyWith(
                color: _theme.focus,
                decoration: TextDecoration.underline,
              ),
            ),
          ),
        ],
      ),
    );
  }

  FileTreeRowDetails _details(
    FileTreeNode node, {
    bool hovered = false,
    bool dropping = false,
    bool pinned = false,
  }) {
    bool selectedAt(int row) =>
        row >= 0 &&
        row < _tree.rows.length &&
        _tree.isSelected(_tree.rows[row].id);
    final selected = _tree.isSelected(node.id);
    final joins = selected && !pinned;

    return FileTreeRowDetails(
      node: node,
      controller: _tree,
      theme: _theme,
      height: _rowHeight,
      isSelected: selected,
      isFocused: _tree.focusedId == node.id,
      isTreeFocused: _hasFocus,
      isHovered: hovered,
      isDropTarget: dropping,
      joinsAbove: joins && selectedAt(node.row - 1),
      joinsBelow: joins && selectedAt(node.row + 1),
      isPinned: pinned,
    );
  }

  Widget _buildRow(BuildContext context, FileTreeRowDetails details) =>
      widget.rowBuilder?.call(context, details) ?? FileTreeRowContent(details);

  String _semanticLabel(FileTreeNode node) {
    final kind = switch (node.isFolder) {
      true => 'folder',
      false => 'file',
    };
    final level = node.depth - _tree.rows.first.depth + 1;
    final problem = switch (node.error) {
      null => '',
      _ => ", couldn't open",
    };
    return '${node.name}, $kind$problem, level $level, '
        '${node.siblingIndex + 1} of ${node.siblingCount}';
  }
}
