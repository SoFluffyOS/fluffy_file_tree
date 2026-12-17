import 'dart:async';

import 'entry.dart';

/// What happened to an entry in a watched folder.
enum FileTreeChangeKind {
  /// An entry appeared.
  created,

  /// An entry's contents or details changed.
  modified,

  /// An entry went away.
  deleted,

  /// The source cannot say what changed: reload the folder.
  unknown,
}

/// A change a [FileTreeSource] reports for a folder it watches.
class FileTreeChange {
  /// Creates a change of [kind] to the entry [id] inside [folderId].
  const FileTreeChange(this.kind, {required this.folderId, this.id});

  /// What happened.
  final FileTreeChangeKind kind;

  /// The folder whose contents changed.
  final String folderId;

  /// The entry that changed, when the source knows it.
  final String? id;
}

/// Where a tree's entries come from.
///
/// Implement [list] for any storage: a disk, an archive, a server or an
/// in-memory model. Implement [watch] to keep open folders up to date.
abstract class FileTreeSource {
  /// Allows subclasses to have const constructors.
  const FileTreeSource();

  /// The entries directly inside the folder [folderId], in any order.
  ///
  /// Throw to report a problem; the tree shows it in place of the folder's
  /// contents and offers to try again.
  Future<List<FileTreeEntry>> list(String folderId);

  /// The entry for [id]. The tree calls this for the root.
  Future<FileTreeEntry> stat(String id);

  /// The ID of the folder holding [id], or null when the source cannot tell
  /// or [id] is the root. [FileTreeController.reveal] needs it.
  String? parentOf(String id) => null;

  /// Changes inside [folderId] while someone listens, or null when the
  /// source cannot watch.
  Stream<FileTreeChange>? watch(String folderId) => null;
}

/// A [FileTreeSource] over entries held in memory, for tests, demos and
/// trees built from data the app already has.
///
/// Folders are maps from name to either a map (a folder) or anything else
/// (a file). IDs are paths joined with `/` under [rootId].
class MemoryTreeSource extends FileTreeSource {
  /// Creates a source over [tree], whose root has the ID [rootId].
  MemoryTreeSource(Map<String, Object?> tree, {this.rootId = '/'})
    : _tree = tree;

  /// The ID of the root folder.
  final String rootId;
  final Map<String, Object?> _tree;
  final _changes = StreamController<FileTreeChange>.broadcast();

  /// How long [list] takes, to show loading states.
  Duration latency = Duration.zero;

  String _join(String folder, String name) =>
      folder.endsWith('/') ? '$folder$name' : '$folder/$name';

  List<String> _parts(String id) {
    if (id == rootId) {
      return const [];
    }
    final prefix = rootId.endsWith('/') ? rootId : '$rootId/';
    if (!id.startsWith(prefix)) {
      throw StateError('Not in this tree: $id');
    }
    return id.substring(prefix.length).split('/');
  }

  Object? _at(String id) {
    Object? node = _tree;
    for (final part in _parts(id)) {
      if (node is! Map<String, Object?> || !node.containsKey(part)) {
        throw StateError('Not found: $id');
      }
      node = node[part];
    }
    return node;
  }

  FileTreeEntry _entry(String id, String name, Object? value) => FileTreeEntry(
    id: id,
    name: name,
    isFolder: value is Map<String, Object?>,
    isHidden: name.startsWith('.'),
    size: value is String ? value.length : null,
  );

  @override
  Future<List<FileTreeEntry>> list(String folderId) async {
    if (latency > Duration.zero) {
      await Future<void>.delayed(latency);
    }
    final folder = _at(folderId);
    if (folder is! Map<String, Object?>) {
      throw StateError('Not a folder: $folderId');
    }
    return [
      for (final MapEntry(:key, :value) in folder.entries)
        _entry(_join(folderId, key), key, value),
    ];
  }

  @override
  Future<FileTreeEntry> stat(String id) async {
    final value = _at(id);
    final parts = _parts(id);
    return _entry(id, parts.isEmpty ? rootId : parts.last, value);
  }

  @override
  String? parentOf(String id) {
    if (id == rootId) {
      return null;
    }
    final slash = id.lastIndexOf('/');
    if (slash < 0) {
      return null;
    }
    final parent = id.substring(0, slash);
    return parent.isEmpty || parent.length < rootId.length ? rootId : parent;
  }

  @override
  Stream<FileTreeChange> watch(String folderId) =>
      _changes.stream.where((change) => change.folderId == folderId);

  /// Puts [value] at [path] (relative to the root, `/`-separated) and
  /// reports the change: a map makes a folder, anything else a file.
  void put(String path, Object? value) {
    final parts = path.split('/');
    var folder = _tree;
    var folderId = rootId;
    for (final part in parts.take(parts.length - 1)) {
      final next = folder[part];
      if (next is! Map<String, Object?>) {
        throw StateError('Not a folder: $part');
      }
      folder = next;
      folderId = _join(folderId, part);
    }
    final existed = folder.containsKey(parts.last);
    folder[parts.last] = value;
    _changes.add(
      FileTreeChange(
        existed ? FileTreeChangeKind.modified : FileTreeChangeKind.created,
        folderId: folderId,
        id: _join(folderId, parts.last),
      ),
    );
  }

  /// Removes the entry at [path] and reports the change.
  void remove(String path) {
    final parts = path.split('/');
    var folder = _tree;
    var folderId = rootId;
    for (final part in parts.take(parts.length - 1)) {
      final next = folder[part];
      if (next is! Map<String, Object?>) {
        throw StateError('Not a folder: $part');
      }
      folder = next;
      folderId = _join(folderId, part);
    }
    folder.remove(parts.last);
    _changes.add(
      FileTreeChange(
        FileTreeChangeKind.deleted,
        folderId: folderId,
        id: _join(folderId, parts.last),
      ),
    );
  }
}
