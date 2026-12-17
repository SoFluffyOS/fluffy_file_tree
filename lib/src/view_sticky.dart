part of 'view.dart';

/// The open folders pinned at the top while their contents scroll.
class _StickyFolders extends StatelessWidget {
  const _StickyFolders({required this.view});

  final _FileTreeViewState view;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: view._scroll,
    builder: (context, _) => _pinned(context),
  );

  Widget _pinned(BuildContext context) {
    final scroll = view._scroll;
    if (!scroll.hasClients) {
      return const SizedBox.shrink();
    }

    final theme = view._theme;
    final rowHeight = view._rowHeight;
    final pinned = stickyFolders(
      view._tree.rows,
      offset: scroll.offset,
      rowHeight: rowHeight,
      viewport: view._viewport,
      limit: theme.stickyFolders,
    );
    if (pinned.isEmpty) {
      return const SizedBox.shrink();
    }

    final bottom = pinned.last.top + rowHeight;
    return Stack(
      children: [
        Positioned(
          left: 0,
          right: 0,
          top: 0,
          height: math.max(0, bottom),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: theme.background,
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
            height: rowHeight,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => _jumpTo(folder.node),
              child: ColoredBox(
                color: theme.background,
                child: view._buildRow(
                  context,
                  view._details(folder.node, pinned: true),
                ),
              ),
            ),
          ),
      ],
    );
  }

  /// Selects [folder] and scrolls its own row back under the pinned rows.
  void _jumpTo(FileTreeNode folder) {
    final scroll = view._scroll;
    final rowHeight = view._rowHeight;
    final levels = folder.depth - view._tree.rows.first.depth;
    final above = levels.clamp(0, view._theme.stickyFolders) * rowHeight;
    final target = folder.row * rowHeight - above;

    view._tree.select(folder.id);
    scroll.jumpTo(target.clamp(0, scroll.position.maxScrollExtent).toDouble());
  }
}
