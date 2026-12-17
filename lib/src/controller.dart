import 'dart:async';
import 'dart:collection';

import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';

import 'entry.dart';
import 'natural.dart';
import 'source.dart';

part 'edit.dart';
part 'node.dart';

/// Orders the entries of one folder. Return a negative number when [a]
/// comes first.
typedef FileTreeComparator = int Function(FileTreeEntry a, FileTreeEntry b);

/// The state of one tree: loaded folders, which are open, the rows on
/// screen, the selection, the focus, the filter and any name being typed.
///
/// Folders load from [source] the first time they open. Open folders are
/// watched when the source can watch, and changes are batched into
/// reloads. Opening or closing a folder changes only that folder's rows,
/// so the cost does not grow with the size of the tree.
///
/// The controller holds no widgets: any view can show [rows] and call its
/// methods. [FileTreeView] is one.
class FileTreeController extends ChangeNotifier {
  /// Creates a tree of [rootId] from [source] and starts loading it.
  ///
  /// With [showRoot] the root is a row of its own; otherwise its children
  /// are the top rows. [sort] orders each folder; by default folders come
  /// first, then names in natural order.
  FileTreeController({
    required this.source,
    required String rootId,
    this.showRoot = false,
    bool showHidden = false,
    FileTreeComparator? sort,
    this.watch = true,
    this.maxLoadedNodes = 50000,
    this.quietPeriod = const Duration(milliseconds: 250),
    this.longestWait = const Duration(seconds: 1),
    this.burstFolders = 64,
  }) : _showHidden = showHidden,
       _sort = sort {
    _root = FileTreeNode._(
      FileTreeEntry(id: rootId, name: rootId, isFolder: true),
      null,
      switch (showRoot) {
        true => 0,
        false => -1,
      },
    );
    _root._expanded = true;
    _nodes[rootId] = _root;
    if (showRoot) {
      _rows.add(_root);
      _root._row = 0;
    }
    _ready = _start();
  }

  /// Where entries come from.
  final FileTreeSource source;

  /// Whether the root has a row of its own.
  final bool showRoot;

  /// Whether open folders follow changes the source reports.
  final bool watch;

  /// How many loaded nodes to keep before closed folders give up their
  /// children. They load again when opened.
  final int maxLoadedNodes;

  /// How long changes must pause before open folders reload.
  final Duration quietPeriod;

  /// The longest open folders wait to reload while changes keep coming.
  final Duration longestWait;

  /// Past this many changed folders in one batch, every open folder
  /// reloads once instead.
  final int burstFolders;

  late final FileTreeNode _root;
  late final Future<void> _ready;
  final _nodes = <String, FileTreeNode>{};
  final List<FileTreeNode> _rows = [];
  late final _rowsView = UnmodifiableListView(_rows);
  bool _showHidden;
  FileTreeComparator? _sort;
  String _filter = '';
  bool _disposed = false;

  final _selection = <String>{};
  String? _anchor;
  String? _focus;
  FileTreeEdit? _edit;

  final _pending = <String>{};
  DateTime? _firstPending;
  Timer? _batch;
  final _reveals = StreamController<FileTreeNode>.broadcast();

  // ---------------------------------------------------------------- state

  /// The root folder.
  FileTreeNode get root => _root;

  /// Completes when the root's first listing has finished.
  Future<void> get ready => _ready;

  /// The visible rows, top to bottom. Read only.
  List<FileTreeNode> get rows => _rowsView;

  /// The loaded node for [id], or null.
  FileTreeNode? nodeOf(String id) => _nodes[id];

  /// How many nodes are loaded.
  int get loadedCount => _nodes.length;

  /// Whether hidden entries show.
  bool get showHidden => _showHidden;
  set showHidden(bool value) {
    if (value == _showHidden) {
      return;
    }

    _showHidden = value;
    _rebuild();
  }

  /// The order of each folder. Null keeps the default: folders first, then
  /// files, each in natural order by name. A comparator replaces that
  /// order entirely.
  FileTreeComparator? get sort => _sort;
  set sort(FileTreeComparator? value) {
    _sort = value;
    for (final node in _nodes.values) {
      if (node._loaded case final children?) {
        _sortChildren(children);
      }
    }
    _rebuild();
  }

  /// Text that rows must contain to show, with the folders above them.
  /// Matches only loaded entries. Empty shows everything.
  String get filter => _filter;
  set filter(String value) {
    final query = value.toLowerCase();
    if (query == _filter) {
      return;
    }

    _filter = query;
    _rebuild();
  }

  bool get _filtering => _filter.isNotEmpty;

  /// The IDs of the open nodes, to save and pass to [expandAll] later.
  Set<String> get expandedIds => {
    for (final node in _nodes.values)
      if (node._expanded && node != _root) node.id,
  };

  /// Rows a view should scroll into sight, such as after [reveal].
  Stream<FileTreeNode> get revealRequests => _reveals.stream;

  // ------------------------------------------------------------ selection

  /// The IDs of the selected rows.
  Set<String> get selection => Set.unmodifiable(_selection);

  /// The selected entries in row order, then any selected entries that are
  /// loaded but not visible.
  List<FileTreeEntry> get selectedEntries {
    final visible = [
      for (final node in _rows)
        if (_selection.contains(node.id)) node,
    ];
    final hidden = [
      for (final id in _selection)
        if (_nodes[id] case final node? when node._row < 0) node,
    ];

    return [
      for (final node in [...visible, ...hidden]) node.entry,
    ];
  }

  /// Whether the entry [id] is selected.
  bool isSelected(String id) => _selection.contains(id);

  /// The row the keyboard acts on.
  String? get focusedId => _focus;

  /// The node of [focusedId], or null.
  FileTreeNode? get focusedNode => switch (_focus) {
    final id? => _nodes[id],
    null => null,
  };

  /// Where a range selection starts.
  String? get anchorId => _anchor;

  /// Moves the keyboard focus to [id] without changing the selection.
  void focus(String? id) {
    if (_focus == id) {
      return;
    }

    _focus = id;
    _notify();
  }

  /// Selects [id] the way a click does: alone, or with [toggle] added or
  /// removed, or with [extend] the range from the anchor.
  void select(String id, {bool toggle = false, bool extend = false}) {
    if (!_nodes.containsKey(id)) {
      return;
    }

    final from = switch (_anchor) {
      final anchor? => _nodes[anchor]?._row ?? -1,
      null => -1,
    };
    final to = _nodes[id]?._row ?? -1;
    if (extend && from >= 0 && to >= 0) {
      if (!toggle) {
        _selection.clear();
      }
      final (start, end) = switch (from < to) {
        true => (from, to),
        false => (to, from),
      };
      for (var i = start; i <= end; i++) {
        _selection.add(_rows[i].id);
      }
      _focus = id;
      _notify();
      return;
    }

    if (!toggle) {
      _selection.clear();
      _selection.add(id);
    } else if (!_selection.remove(id)) {
      _selection.add(id);
    }
    _anchor = id;
    _focus = id;
    _notify();
  }

  /// Selects every visible row.
  void selectAll() {
    _selection.addAll([
      for (final node in _rows)
        if (!node.isDraft) node.id,
    ]);
    _notify();
  }

  /// Selects nothing.
  void clearSelection() {
    if (_selection.isEmpty) {
      return;
    }

    _selection.clear();
    _notify();
  }

  // ---------------------------------------------------------- open, close

  /// Opens [node] and loads its children if needed.
  Future<void> expand(FileTreeNode node) async {
    if (!node.isExpandable || node._disposed || node.isDraft) {
      return;
    }

    if (!node._expanded) {
      node._expanded = true;
      if (_filtering) {
        _rebuild();
      } else {
        _insertSpan(node);
      }
      _subscribe(node);
      _notify();
    }
    if (!node.isLoaded || node._stale) {
      await _load(node);
    }
  }

  /// Closes [node].
  void collapse(FileTreeNode node) {
    final isHiddenRoot = node == _root && !showRoot;
    if (!node._expanded || isHiddenRoot) {
      return;
    }

    node._expanded = false;
    if (_edit case final edit? when edit.node.isInside(node)) {
      _finishEdit(null);
    }
    if (_filtering) {
      _rebuild();
      return;
    }

    _removeSpan(node);
    _moveFocusOutOf(node);
    _unsubscribe(node);
    _notify();
  }

  /// Opens or closes [node].
  Future<void> toggle(FileTreeNode node) async {
    if (node._expanded) {
      collapse(node);
      return;
    }

    await expand(node);
  }

  /// Opens the nodes with the given IDs that are loaded or become loaded
  /// as their parents open, such as a saved [expandedIds].
  Future<void> expandAll(Iterable<String> ids) async {
    final wanted = ids.toSet();
    Future<void> open(FileTreeNode node) async {
      await expand(node);
      final next = [
        for (final child in node._loaded ?? const <FileTreeNode>[])
          if (child.isExpandable && wanted.contains(child.id)) child,
      ];
      await Future.wait(next.map(open));
    }

    await _ready;
    await open(_root);
  }

  /// Opens the nodes inside [node], one level down, loading them.
  Future<void> expandChildren(FileTreeNode node) async {
    await expand(node);
    await Future.wait([
      for (final child in node._shown)
        if (child.isExpandable) expand(child),
    ]);
  }

  /// Closes every node.
  void collapseAll() {
    _finishEdit(null);
    for (final node in _nodes.values) {
      if (node == _root && !showRoot) {
        continue;
      }
      if (node._expanded) {
        _unsubscribe(node);
      }
      node._expanded = false;
    }
    _rebuild();
  }

  /// Opens the folders above [id], loading them, then focuses, selects and
  /// scrolls to it. Needs [FileTreeSource.parentOf].
  Future<bool> reveal(String id, {bool select = true}) async {
    await _ready;

    // The folders to open, nearest first, up to one already open on screen.
    final chain = <String>[];
    for (var parent = source.parentOf(id); parent != null;) {
      chain.add(parent);
      final node = _nodes[parent];
      final openOnScreen = node != null && node._expanded && _inRows(node);
      if (parent == _root.id || openOnScreen) {
        break;
      }
      parent = source.parentOf(parent);
    }
    for (final folderId in chain.reversed) {
      final folder = _nodes[folderId];
      if (folder == null) {
        return false;
      }
      await expand(folder);
    }

    final node = _nodes[id];
    if (node == null || node._row < 0) {
      return false;
    }
    if (select) {
      this.select(id);
    } else {
      focus(id);
    }
    _reveals.add(node);
    return true;
  }

  // ---------------------------------------------------------------- edits

  /// The entry being named, or null.
  FileTreeEdit? get edit => _edit;

  /// Shows a name field in [id]'s row. Completes with the name typed, or
  /// null when the edit is cancelled or replaced.
  ///
  /// The tree does not rename anything: do that with the name, then let
  /// the source's watch or [refresh] show it. [check] can refuse names,
  /// such as one a sibling already has.
  Future<String?> startRename(String id, {FileTreeNameCheck? check}) async {
    final node = _nodes[id];
    if (node == null || node._row < 0 || node == _root) {
      return null;
    }

    _finishEdit(null);
    final edit = FileTreeEdit._(node, check);
    _edit = edit;
    select(id);
    _reveals.add(node);
    return edit._done.future;
  }

  /// Opens the folder [folderId] and shows an empty row in it with a name
  /// field, for a new folder when [isFolder], or else a new file.
  /// Completes with the name typed, or null when the edit is cancelled or
  /// replaced.
  ///
  /// The tree creates nothing: do that with the name, then let the
  /// source's watch or [refresh] show it.
  Future<String?> startCreate(
    String folderId, {
    required bool isFolder,
    FileTreeNameCheck? check,
  }) async {
    final folder = _nodes[folderId];
    if (folder == null || !folder.isFolder) {
      return null;
    }

    _finishEdit(null);
    await expand(folder);
    if (_disposed || folder._disposed || !_open(folder) || !_inRows(folder)) {
      return null;
    }

    final draft = FileTreeNode._(
      FileTreeEntry(id: '$folderId\u0000new', name: '', isFolder: isFolder),
      folder,
      folder.depth + 1,
      draft: true,
    );
    final edit = FileTreeEdit._(draft, check);
    _edit = edit;
    _rebuildFolder(folder);
    _notify();
    _reveals.add(draft);
    return edit._done.future;
  }

  /// Ends the edit with [name]. Returns why the name cannot be used and
  /// keeps editing, or returns null once done. An empty or unchanged name
  /// cancels the edit.
  String? commitEdit(String name) {
    final edit = _edit;
    if (edit == null) {
      return null;
    }

    final trimmed = name.trim();
    final unchanged = !edit.isNew && trimmed == edit.node.name;
    if (trimmed.isEmpty || unchanged) {
      _finishEdit(null);
      return null;
    }

    final problem = edit.check(trimmed);
    if (problem != null) {
      return problem;
    }

    _finishEdit(trimmed);
    return null;
  }

  /// Ends the edit without a name.
  void cancelEdit() => _finishEdit(null);

  void _finishEdit(String? name) {
    final edit = _edit;
    if (edit == null) {
      return;
    }

    _edit = null;
    if (edit.node.parent case final folder? when edit.isNew) {
      _rebuildFolder(folder);
    }
    _notify();
    edit._done.complete(name);
  }

  // -------------------------------------------------------------- loading

  /// Reloads the node [id], or the root. A call while that node loads
  /// makes exactly one more load after it.
  Future<void> refresh([String? id]) {
    final node = switch (id) {
      final id? => _nodes[id],
      null => _root,
    };
    if (node == null || !node.isExpandable) {
      return Future<void>.value();
    }

    return _load(node);
  }

  Future<void> _start() async {
    try {
      final entry = await source.stat(_root.id);
      if (_disposed) {
        return;
      }
      _root._entryValue = entry;
    } on Object {
      // The root's own details are cosmetic; its listing reports problems.
    }

    _subscribe(_root);
    await _load(_root);
  }

  Future<void> _load(FileTreeNode node) {
    if (node._running case final running?) {
      node._runAgain = true;
      return running;
    }

    return node._running = _loadUntilCurrent(node);
  }

  Future<void> _loadUntilCurrent(FileTreeNode node) async {
    try {
      do {
        node._runAgain = false;
        await _loadOnce(node);
      } while (node._runAgain && !node._disposed && !_disposed);
    } finally {
      node._running = null;
    }
  }

  Future<void> _loadOnce(FileTreeNode node) async {
    final generation = ++node._generation;
    bool current() =>
        !_disposed && !node._disposed && generation == node._generation;

    node._loading = true;
    _notify();
    try {
      final entries = await source.list(node.id);
      if (!current()) {
        return;
      }
      node._error = null;
      _applyChildren(node, entries);
    } on Object catch (error) {
      if (!current()) {
        return;
      }
      node._error = error;
      node._loaded ??= [];
      _rebuildFolder(node);
    } finally {
      if (current()) {
        node._loading = false;
        _notify();
      }
    }
  }

  void _applyChildren(FileTreeNode node, List<FileTreeEntry> entries) {
    final old = {
      for (final child in node._loaded ?? const <FileTreeNode>[])
        child.id: child,
    };
    final children = <FileTreeNode>[];
    for (final entry in entries) {
      final kept = old.remove(entry.id);
      final sameKind =
          kept != null &&
          kept.isFolder == entry.isFolder &&
          kept.isExpandable == entry.isExpandable;
      if (kept != null && sameKind) {
        kept._entryValue = entry;
        children.add(kept);
        continue;
      }
      if (kept != null) {
        _disposeTree(kept);
      }
      final child = FileTreeNode._(entry, node, node.depth + 1);
      _nodes[entry.id] = child;
      children.add(child);
    }
    old.values.forEach(_disposeTree);

    _sortChildren(children);
    node._loaded = children;
    node._stale = false;
    _rebuildFolder(node);

    _selection.removeWhere((id) => !_nodes.containsKey(id));
    if (_focus case final id? when !_nodes.containsKey(id)) {
      _focus = null;
    }
    if (_edit case final edit? when edit.node._disposed) {
      _finishEdit(null);
    }
    _limitMemory();
  }

  void _sortChildren(List<FileTreeNode> children) {
    if (_sort case final custom?) {
      children.sort((a, b) => custom(a.entry, b.entry));
      return;
    }

    children.sort((a, b) {
      if (a.isFolder != b.isFolder) {
        return switch (a.isFolder) {
          true => -1,
          false => 1,
        };
      }

      return compareNaturalLower(a._lower, b._lower, a.name, b.name);
    });
  }

  void _disposeTree(FileTreeNode node) {
    node._disposed = true;
    node._row = -1;
    _unsubscribe(node);
    if (_nodes[node.id] == node) {
      _nodes.remove(node.id);
    }
    for (final child in node._loaded ?? const <FileTreeNode>[]) {
      _disposeTree(child);
    }
  }

  // ----------------------------------------------------------------- rows

  bool _visible(FileTreeNode node) {
    if (!_showHidden && node.entry.isHidden) {
      return false;
    }
    if (_filtering) {
      return node._matchesSelf || node._matchesBelow;
    }

    return true;
  }

  bool _open(FileTreeNode node) =>
      node._expanded || (_filtering && node._matchesBelow);

  void _refreshShown(FileTreeNode node) {
    final shown = [
      for (final child in node._loaded ?? const <FileTreeNode>[])
        if (_visible(child)) child,
    ];
    for (var i = 0; i < shown.length; i++) {
      shown[i]
        .._siblingIndex = i
        .._siblingCount = shown.length;
    }
    node._shown = shown;
  }

  /// The children [node] shows as rows: its shown children, with the draft
  /// of a new entry first among folders or first among files.
  List<FileTreeNode> _rowChildren(FileTreeNode node) {
    final shown = node._shown;
    final edit = _edit;
    if (edit == null || !edit.isNew || edit.node.parent != node) {
      return shown;
    }

    final draft = edit.node;
    final at = switch (draft.isFolder) {
      true => 0,
      false => shown.indexWhere((child) => !child.isFolder),
    };
    final index = switch (at) {
      < 0 => shown.length,
      _ => at,
    };
    return [...shown.sublist(0, index), draft, ...shown.sublist(index)];
  }

  void _addSpan(FileTreeNode node, List<FileTreeNode> into) {
    for (final child in _rowChildren(node)) {
      into.add(child);
      if (child.isExpandable && _open(child)) {
        _addSpan(child, into);
      }
    }
  }

  bool _inRows(FileTreeNode node) =>
      node._row >= 0 || (node == _root && !showRoot);

  void _renumber(int from) {
    for (var i = from; i < _rows.length; i++) {
      _rows[i]._row = i;
    }
  }

  void _insertSpan(FileTreeNode node) {
    if (!_inRows(node) || !_open(node)) {
      return;
    }

    final span = <FileTreeNode>[];
    _addSpan(node, span);
    final at = node._row + 1;
    _rows.insertAll(at, span);
    _renumber(at);
  }

  void _removeSpan(FileTreeNode node) {
    if (!_inRows(node)) {
      return;
    }

    final start = node._row + 1;
    var end = start;
    while (end < _rows.length && _rows[end].depth > node.depth) {
      _rows[end]._row = -1;
      end++;
    }
    _rows.removeRange(start, end);
    _renumber(start);
  }

  /// Applies a node's new children to the rows.
  void _rebuildFolder(FileTreeNode node) {
    if (_filtering) {
      _rebuild();
      return;
    }

    _refreshShown(node);
    if (!_open(node)) {
      return;
    }
    _removeSpan(node);
    _insertSpan(node);
  }

  /// Recomputes every rule and row: after the filter, hidden items or the
  /// order change.
  void _rebuild() {
    if (_filtering) {
      _matchFilter(_root);
    }
    for (final node in _nodes.values) {
      node._row = -1;
      if (node.isLoaded) {
        _refreshShown(node);
      }
    }

    _rows.clear();
    if (showRoot) {
      _rows.add(_root);
    }
    if (_open(_root) || !showRoot) {
      _addSpan(_root, _rows);
    }
    _renumber(0);

    if (_focus case final id? when (_nodes[id]?._row ?? -1) < 0) {
      _focus = null;
    }
    _notify();
  }

  bool _matchFilter(FileTreeNode node) {
    node._matchesSelf = node._lower.contains(_filter);
    var below = false;
    for (final child in node._loaded ?? const <FileTreeNode>[]) {
      if (!_showHidden && child.entry.isHidden) {
        child
          .._matchesSelf = false
          .._matchesBelow = false;
        continue;
      }
      if (_matchFilter(child)) {
        below = true;
      }
    }
    node._matchesBelow = below;
    return node._matchesSelf || below;
  }

  void _moveFocusOutOf(FileTreeNode folder) {
    final focused = focusedNode;
    if (focused == null || focused._row >= 0) {
      return;
    }

    if (focused.isInside(folder)) {
      _focus = folder.id;
    }
  }

  // --------------------------------------------------------------- memory

  void _limitMemory() {
    if (_nodes.length <= maxLoadedNodes) {
      return;
    }

    final candidates = <(FileTreeNode, int)>[];
    int count(FileTreeNode node) {
      var total = 1;
      for (final child in node._loaded ?? const <FileTreeNode>[]) {
        total += count(child);
      }
      final droppable =
          node != _root &&
          node.isLoaded &&
          !node._expanded &&
          node._running == null &&
          !_holdsSelection(node);
      if (droppable && total > 1) {
        candidates.add((node, total));
      }
      return total;
    }

    count(_root);
    candidates.sort((a, b) => b.$2.compareTo(a.$2));

    var excess = _nodes.length - maxLoadedNodes;
    for (final (node, total) in candidates) {
      if (excess <= 0) {
        break;
      }
      final children = node._loaded;
      if (node._disposed || children == null) {
        continue;
      }
      children.forEach(_disposeTree);
      node._loaded = null;
      node._shown = const [];
      node._stale = false;
      excess -= total - 1;
    }
  }

  bool _holdsSelection(FileTreeNode folder) {
    for (final id in _selection) {
      if (_nodes[id]?.isInside(folder) ?? false) {
        return true;
      }
    }

    return false;
  }

  // ------------------------------------------------------------- watching

  void _subscribe(FileTreeNode node) {
    if (!watch || node._watching != null) {
      return;
    }

    node._watching = source
        .watch(node.id)
        ?.listen((change) => _changed(change.folderId), onError: (Object _) {});
  }

  void _unsubscribe(FileTreeNode node) {
    final watching = node._watching;
    if (watching == null) {
      return;
    }

    unawaited(watching.cancel());
    node._watching = null;
    // Changes are not followed while closed, so the next open reloads.
    if (node.isLoaded) {
      node._stale = true;
    }
  }

  void _changed(String folderId) {
    if (_disposed) {
      return;
    }

    _pending.add(folderId);
    final now = clock.now();
    final first = _firstPending ??= now;
    final waited = now.difference(first);
    _batch?.cancel();
    _batch = Timer(switch (waited >= longestWait) {
      true => Duration.zero,
      false => quietPeriod,
    }, _reloadChanged);
  }

  void _reloadChanged() {
    _firstPending = null;
    final folders = _pending.toList();
    _pending.clear();

    final targets = switch (folders.length > burstFolders) {
      true => [
        for (final node in _nodes.values)
          if (node.isLoaded && _open(node)) node,
      ],
      false => [for (final id in folders) ?_nodes[id]],
    };
    for (final node in targets) {
      if (_open(node) || node == _root) {
        unawaited(_load(node));
      } else {
        node._stale = true;
      }
    }
  }

  // ---------------------------------------------------------------- misc

  void _notify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    final edit = _edit;
    _edit = null;
    _disposed = true;
    edit?._done.complete(null);
    _batch?.cancel();
    for (final node in _nodes.values) {
      unawaited(node._watching?.cancel());
      node._watching = null;
    }
    unawaited(_reveals.close());
    super.dispose();
  }
}
