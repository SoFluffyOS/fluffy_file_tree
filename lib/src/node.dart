part of 'controller.dart';

/// A loaded entry in a [FileTreeController]: the entry and its place and
/// state in the tree.
///
/// Only the controller changes nodes. A reload keeps the node of every
/// entry whose ID stays, with its state and children.
class FileTreeNode {
  FileTreeNode._(FileTreeEntry entry, this.parent, this.depth)
    : _entry = entry,
      _lower = entry.name.toLowerCase();

  FileTreeEntry _entry;
  String _lower;

  /// The folder holding this node, or null for the root.
  final FileTreeNode? parent;

  /// How far the node is indented: 0 for the top rows of the tree.
  final int depth;

  List<FileTreeNode>? _loaded;
  List<FileTreeNode> _shown = const [];
  bool _expanded = false;
  bool _loading = false;
  bool _stale = false;
  bool _disposed = false;
  Object? _error;
  int _row = -1;
  int _siblingIndex = 0;
  int _siblingCount = 1;
  bool _matchesSelf = false;
  bool _matchesBelow = false;

  int _generation = 0;
  Future<void>? _running;
  bool _runAgain = false;
  StreamSubscription<FileTreeChange>? _watching;

  /// The entry as the source last reported it.
  FileTreeEntry get entry => _entry;

  /// The entry's ID.
  String get id => _entry.id;

  /// The entry's name.
  String get name => _entry.name;

  /// Whether the node is a folder.
  bool get isFolder => _entry.isFolder;

  /// Whether the folder is open.
  bool get isExpanded => _expanded;

  /// Whether the folder's children are loading.
  bool get isLoading => _loading;

  /// Whether the folder's children have been loaded.
  bool get isLoaded => _loaded != null;

  /// Why the folder could not be listed on its last attempt, or null.
  Object? get error => _error;

  /// The children the tree shows under the current rules, such as hidden
  /// items and the filter. Empty until the folder loads.
  List<FileTreeNode> get children => List.unmodifiable(_shown);

  /// The row index this node is drawn at, or -1 when it is not visible.
  int get row => _row;

  /// The node's position among the children its parent shows, from 0.
  int get siblingIndex => _siblingIndex;

  /// How many children the node's parent shows.
  int get siblingCount => _siblingCount;

  /// Whether the node's name contains the filter text.
  bool get matchesFilter => _matchesSelf;

  /// Whether the node left the tree, after a reload or a collapse that
  /// freed memory.
  bool get isDisposed => _disposed;

  set _entryValue(FileTreeEntry value) {
    if (value.name != _entry.name) _lower = value.name.toLowerCase();
    _entry = value;
  }

  @override
  String toString() => 'FileTreeNode($id)';
}
