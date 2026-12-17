import 'package:flutter/foundation.dart';

/// One file or folder as a [FileTreeSource] reports it.
///
/// [id] is opaque to the tree: a path for local files, a key for anything
/// else. It must be unique within its source.
@immutable
class FileTreeEntry {
  /// Creates an entry.
  const FileTreeEntry({
    required this.id,
    required this.name,
    required this.isFolder,
    bool? isExpandable,
    this.isHidden = false,
    this.size,
    this.modified,
    this.data,
  }) : isExpandable = isExpandable ?? isFolder;

  /// Identifies the entry within its source.
  final String id;

  /// The name the tree shows.
  final String name;

  /// Whether the entry is a folder: it can take drops, and it sorts before
  /// files by default.
  final bool isFolder;

  /// Whether the entry has children to list: every folder, and a file the
  /// source nests other files under, such as generated files under their
  /// source file. The tree lists it with [FileTreeSource.list] like a
  /// folder. Defaults to [isFolder].
  final bool isExpandable;

  /// Whether the entry is hidden unless the tree shows hidden items.
  final bool isHidden;

  /// The size in bytes, when the source knows it.
  final int? size;

  /// When the entry last changed, when the source knows it.
  final DateTime? modified;

  /// Anything the app wants to carry with the entry.
  final Object? data;

  /// The part of [name] after its last dot, in lower case, or empty.
  String get extension {
    final dot = name.lastIndexOf('.');
    if (dot <= 0 || dot == name.length - 1 || isFolder) {
      return '';
    }
    return name.substring(dot + 1).toLowerCase();
  }

  /// A copy with the given fields replaced.
  FileTreeEntry copyWith({
    String? name,
    bool? isExpandable,
    bool? isHidden,
    int? size,
    DateTime? modified,
    Object? data,
  }) => FileTreeEntry(
    id: id,
    name: name ?? this.name,
    isFolder: isFolder,
    isExpandable: isExpandable ?? this.isExpandable,
    isHidden: isHidden ?? this.isHidden,
    size: size ?? this.size,
    modified: modified ?? this.modified,
    data: data ?? this.data,
  );

  @override
  bool operator ==(Object other) =>
      other is FileTreeEntry &&
      other.id == id &&
      other.name == name &&
      other.isFolder == isFolder &&
      other.isExpandable == isExpandable &&
      other.isHidden == isHidden &&
      other.size == size &&
      other.modified == modified &&
      other.data == data;

  @override
  int get hashCode => Object.hash(
    id,
    name,
    isFolder,
    isExpandable,
    isHidden,
    size,
    modified,
    data,
  );

  @override
  String toString() => 'FileTreeEntry($id${isFolder ? '/' : ''})';
}
