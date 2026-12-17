part of 'controller.dart';

/// Checks a name typed for an entry. Returns why it cannot be used, or null
/// when it can.
typedef FileTreeNameCheck = String? Function(String name);

/// An entry being named in its row: renamed, or created.
///
/// Start one with [FileTreeController.startRename] or
/// [FileTreeController.startCreate]; end it with
/// [FileTreeController.commitEdit] or [FileTreeController.cancelEdit].
class FileTreeEdit {
  FileTreeEdit._(this.node, this._check);

  /// The row being named. A draft node when creating: see
  /// [FileTreeNode.isDraft].
  final FileTreeNode node;

  final FileTreeNameCheck? _check;
  final _done = Completer<String?>();

  /// Whether the edit creates an entry rather than renaming one.
  bool get isNew => node.isDraft;

  /// The name the field starts with: empty when creating.
  String get initialName => node.name;

  /// The folder the entry is or will be in.
  FileTreeNode? get folder => node.parent;

  /// Why [name] cannot be used, or null when it can. An empty name is
  /// always allowed: committing it cancels the edit.
  String? check(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      return null;
    }

    return _check?.call(trimmed);
  }
}
