part of 'view.dart';

/// One row of the list: its look from the row builder, wrapped in the
/// tree's input, drag and drop and semantics.
class _TreeRow extends StatefulWidget {
  const _TreeRow({
    super.key,
    required this.node,
    required this.view,
    required this.width,
  });

  final FileTreeNode node;
  final _FileTreeViewState view;
  final double width;

  @override
  State<_TreeRow> createState() => _TreeRowState();
}

class _TreeRowState extends State<_TreeRow> {
  static const _openOnHover = Duration(milliseconds: 700);

  bool _hovered = false;
  bool _dropping = false;
  Timer? _openLater;

  @override
  void dispose() {
    _openLater?.cancel();
    super.dispose();
  }

  void _setHovered(bool hovered) {
    if (hovered != _hovered) {
      setState(() => _hovered = hovered);
    }
  }

  void _setDropping(bool dropping) {
    if (dropping != _dropping) {
      setState(() => _dropping = dropping);
    }
  }

  @override
  Widget build(BuildContext context) {
    final view = widget.view;
    final node = widget.node;
    final details = view._details(node, hovered: _hovered, dropping: _dropping);

    Widget row = MouseRegion(
      onEnter: (_) => _setHovered(true),
      onExit: (_) => _setHovered(false),
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: (event) => view._pointerDown(node, event, widget.width),
        onPointerMove: view._pointerMove,
        onPointerUp: (event) => view._pointerUp(node, event),
        onPointerCancel: (_) => view._pointer.longPress?.cancel(),
        child: view._buildRow(context, details),
      ),
    );
    // Dragging needs an Overlay for its feedback; without one, nothing
    // here can drag.
    final canDrag =
        view.widget.onDrop != null &&
        Overlay.maybeOf(context) != null &&
        !node.isDraft &&
        !details.isEditing;
    if (canDrag) {
      row = _draggable(row);
      if (node.isFolder) {
        row = _dropTarget(row);
      }
    }

    return _semantics(details, RepaintBoundary(child: row));
  }

  Widget _draggable(Widget row) {
    final view = widget.view;
    final tree = view._tree;
    final node = widget.node;
    final theme = view._theme;
    final data = FileTreeDragData(tree);

    return SlopDraggable<FileTreeDragData>(
      data: data,
      dragAnchorStrategy: pointerDragAnchorStrategy,
      feedbackOffset: const Offset(12, 8),
      onDragStarted: () {
        view._pointer.dragging = true;
        data.entries = switch (tree.isSelected(node.id)) {
          true => tree.selectedEntries,
          false => [node.entry],
        };
      },
      onDragEnd: (_) => view._dragEnded(),
      onDraggableCanceled: (_, _) => view._dragEnded(),
      feedback: Builder(
        builder: (context) => DragLabel(
          data: data,
          style: theme.textStyle.copyWith(color: theme.foreground),
          background: theme.background,
          icon: switch (node.isFolder) {
            true => FolderIcon(color: theme.folderColor, size: theme.iconSize),
            false => FileIcon(color: theme.fileColor, size: theme.iconSize),
          },
        ),
      ),
      child: row,
    );
  }

  Widget _dropTarget(Widget row) {
    final view = widget.view;
    final node = widget.node;

    return DragTarget<FileTreeDragData>(
      onWillAcceptWithDetails: (details) {
        final accepts = view._canDrop(details.data.entries, node);
        if (accepts && !node.isExpanded) {
          _openLater?.cancel();
          _openLater = Timer(_openOnHover, () {
            if (mounted && _dropping) {
              unawaited(view._tree.expand(node));
            }
          });
        }
        _setDropping(accepts);
        return accepts;
      },
      onLeave: (_) {
        _openLater?.cancel();
        _setDropping(false);
      },
      onMove: (details) => view._dragMoved(details.offset),
      onAcceptWithDetails: (details) {
        _openLater?.cancel();
        _setDropping(false);
        view._drop(details.data, node);
      },
      builder: (context, _, _) => row,
    );
  }

  Widget _semantics(FileTreeRowDetails details, Widget row) {
    final view = widget.view;
    final tree = view._tree;
    final node = widget.node;
    if (node.isDraft || details.isEditing) {
      return row;
    }

    final expandable = node.isExpandable;
    return Semantics(
      container: true,
      excludeSemantics: true,
      label: view._semanticLabel(node),
      selected: details.isSelected,
      focused: details.isFocused && details.isTreeFocused,
      expanded: switch (expandable) {
        true => node.isExpanded,
        false => null,
      },
      onTap: () {
        tree.select(node.id);
        view._activate(node);
      },
      onLongPress: () => tree.select(node.id, toggle: true),
      onExpand: switch (expandable && !node.isExpanded) {
        true => () => unawaited(tree.expand(node)),
        false => null,
      },
      onCollapse: switch (expandable && node.isExpanded) {
        true => () => tree.collapse(node),
        false => null,
      },
      child: row,
    );
  }
}
