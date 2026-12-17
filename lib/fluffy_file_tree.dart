/// A fast file and folder tree: lazy loading, live changes, selection,
/// inline renaming, keyboard, touch, drag and drop and sticky folders.
///
/// [FileTreeController] holds a tree's state over a [FileTreeSource], with
/// no widgets: build any UI on it. [FileTreeView] is a complete view whose
/// rows you can restyle or replace with a `rowBuilder`. For files on disk,
/// import `package:fluffy_file_tree/io.dart` and use `LocalTreeSource`.
library;

export 'src/controller.dart';
export 'src/drag.dart' show FileTreeDragData;
export 'src/entry.dart';
export 'src/icons.dart';
export 'src/name_field.dart';
export 'src/natural.dart' show compareNatural;
export 'src/row.dart';
export 'src/source.dart';
export 'src/sticky.dart';
export 'src/theme.dart';
export 'src/view.dart';
