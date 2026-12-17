/// A fast file and folder tree: lazy loading, live changes, selection,
/// keyboard, touch, drag and drop and sticky folders.
///
/// Create a [FileTreeController] over a [FileTreeSource] and show it with
/// a [FileTreeView]. For files on disk, import
/// `package:fluffy_file_tree/io.dart` and use `LocalTreeSource`.
library;

export 'src/controller.dart';
export 'src/drag.dart' show FileTreeDragData, FileTreeDragFeedback;
export 'src/entry.dart';
export 'src/icons.dart';
export 'src/natural.dart';
export 'src/row.dart' show FileTreeRowContent;
export 'src/source.dart';
export 'src/sticky.dart';
export 'src/theme.dart';
export 'src/view.dart';
