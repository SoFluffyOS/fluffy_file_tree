/// A [FileTreeSource] over the device's own folders, for apps that can use
/// `dart:io`: Windows, macOS, Linux, Android and iOS. Not for the web.
///
/// ```dart
/// import 'package:fluffy_file_tree/fluffy_file_tree.dart';
/// import 'package:fluffy_file_tree/io.dart';
///
/// final tree = FileTreeController(
///   source: LocalTreeSource(),
///   rootId: '/home/me/project',
/// );
/// ```
library;

import 'dart:async';
import 'dart:ffi';
import 'dart:io';

import 'package:ffi/ffi.dart';
import 'package:path/path.dart' as p;

import 'fluffy_file_tree.dart';

/// Lists folders on the device's file system. Entry IDs are absolute,
/// normalized paths.
///
/// Names starting with a dot are hidden everywhere, and on Windows so are
/// items with the Hidden attribute. Folders reached through links show as
/// folders.
class LocalTreeSource extends FileTreeSource {
  /// Creates a source. With [details], entries carry their size and when
  /// they changed, at the cost of one more file system call per entry.
  const LocalTreeSource({this.details = false});

  /// Whether entries carry their size and modified time.
  final bool details;

  /// The ID [LocalTreeSource] uses for [path]: absolute and normalized.
  static String idOf(String path) => p.normalize(p.absolute(path));

  @override
  Future<List<FileTreeEntry>> list(String folderId) async {
    final folder = Directory(folderId);
    final entries = <Future<FileTreeEntry?>>[];
    await for (final item in folder.list(followLinks: false)) {
      entries.add(_entry(item.path, item));
    }
    return [for (final entry in await Future.wait(entries)) ?entry];
  }

  @override
  Future<FileTreeEntry> stat(String id) async {
    final type = await FileSystemEntity.type(id);
    if (type == FileSystemEntityType.notFound) {
      throw FileSystemException('Not found', id);
    }
    final entry = await _entry(id, null);
    if (entry == null) {
      throw FileSystemException('Not found', id);
    }
    return entry;
  }

  @override
  String? parentOf(String id) {
    final parent = p.dirname(id);
    return parent == id ? null : parent;
  }

  @override
  Stream<FileTreeChange>? watch(String folderId) {
    if (!FileSystemEntity.isWatchSupported) {
      return null;
    }
    final folder = Directory(folderId);
    return folder
        .watch()
        .map((event) {
          final kind = switch (event.type) {
            FileSystemEvent.create => FileTreeChangeKind.created,
            FileSystemEvent.delete => FileTreeChangeKind.deleted,
            FileSystemEvent.modify => FileTreeChangeKind.modified,
            _ => FileTreeChangeKind.unknown,
          };
          final path = idOf(event.path);
          if (event is FileSystemMoveEvent) {
            return FileTreeChange(
              FileTreeChangeKind.unknown,
              folderId: folderId,
            );
          }
          return FileTreeChange(
            kind,
            folderId: folderId,
            id: path == folderId ? null : path,
          );
        })
        .handleError(
          (Object _) {},
          // A folder that goes away ends its watch; the tree reloads the
          // parent from its own watch.
          test: (error) => error is FileSystemException,
        );
  }

  Future<FileTreeEntry?> _entry(String path, FileSystemEntity? item) async {
    var isFolder = item is Directory;
    if (item == null || item is Link) {
      try {
        isFolder =
            await FileSystemEntity.type(path) == FileSystemEntityType.directory;
      } on FileSystemException {
        isFolder = false;
      }
    }
    final name = p.basename(path).isEmpty ? path : p.basename(path);
    int? size;
    DateTime? modified;
    if (details) {
      try {
        final stat = await FileStat.stat(path);
        if (stat.type == FileSystemEntityType.notFound && item == null) {
          return null;
        }
        size = isFolder ? null : stat.size;
        modified = stat.modified;
      } on FileSystemException {
        // Keep the entry without details.
      }
    }
    return FileTreeEntry(
      id: path,
      name: name,
      isFolder: isFolder,
      isHidden: name.startsWith('.') || _hiddenOnWindows(path),
      size: size,
      modified: modified,
    );
  }
}

const _fileAttributeHidden = 0x2;
const _invalidFileAttributes = 0xFFFFFFFF;

typedef _GetFileAttributesNative = Uint32 Function(Pointer<Utf16> path);
typedef _GetFileAttributes = int Function(Pointer<Utf16> path);

final _getFileAttributes = Platform.isWindows
    ? DynamicLibrary.open(
        'kernel32.dll',
      ).lookupFunction<_GetFileAttributesNative, _GetFileAttributes>(
        'GetFileAttributesW',
      )
    : null;

bool _hiddenOnWindows(String path) {
  final get = _getFileAttributes;
  if (get == null) {
    return false;
  }
  // A drive's root reports Hidden and System but is never hidden.
  if (p.rootPrefix(path) == path) {
    return false;
  }
  final native = path.toNativeUtf16();
  try {
    final attributes = get(native);
    return attributes != _invalidFileAttributes &&
        attributes & _fileAttributeHidden != 0;
  } finally {
    calloc.free(native);
  }
}
