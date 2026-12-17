import 'dart:math' as math;

import 'controller.dart';

/// A folder pinned at the top of the tree while its contents scroll by:
/// its `node`, and `top`, how far from the top it is drawn. `top` shrinks
/// while the row after the folder's contents pushes it out.
typedef StickyFolder = ({FileTreeNode node, double top});

/// The open folders to pin above [rows] scrolled by [offset], each row
/// [rowHeight] high, at most [limit] of them and never more than 40% of a
/// [viewport] that high.
///
/// The cost grows with the number pinned and their depth, never with the
/// number of rows.
List<StickyFolder> stickyFolders(
  List<FileTreeNode> rows, {
  required double offset,
  required double rowHeight,
  required double viewport,
  required int limit,
}) {
  final most = math.min(limit, (viewport * .4 / rowHeight).floor());
  if (rows.isEmpty || most <= 0 || offset <= 0) {
    return const [];
  }
  final baseDepth = rows.first.depth;
  final pinned = <StickyFolder>[];
  while (pinned.length < most) {
    final slotTop = pinned.length * rowHeight;
    // The row under this slot, and the folder above it at this level.
    final under = ((offset + slotTop) / rowHeight).floor();
    if (under >= rows.length) {
      break;
    }
    final row = rows[under];
    final depth = baseDepth + pinned.length;
    if (row.depth < depth) {
      break;
    }
    var folder = row;
    while (folder.depth > depth) {
      folder = folder.parent!;
    }
    final folderTop = folder.row * rowHeight - offset;
    final hasContents =
        folder.row + 1 < rows.length && rows[folder.row + 1].depth > depth;
    if (folderTop >= slotTop || !hasContents) {
      break;
    }
    // The folder's contents end with the row under the slot when the next
    // row is not inside it: the next row pushes the pinned folder up.
    final next = under + 1;
    final endsHere = next >= rows.length || rows[next].depth <= depth;
    if (endsHere) {
      final nextTop = next * rowHeight - offset;
      final top = math.min(slotTop, nextTop - rowHeight);
      pinned.add((node: folder, top: top));
      break;
    }
    pinned.add((node: folder, top: slotTop));
  }
  return pinned;
}
