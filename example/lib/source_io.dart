import 'dart:io';

import 'package:fluffy_file_tree/fluffy_file_tree.dart';
import 'package:fluffy_file_tree/io.dart';

/// The folder named on the command line, or the current folder.
(FileTreeSource, String) openSource(List<String> args) {
  final folder = args.isNotEmpty ? args.first : Directory.current.path;
  return (const LocalTreeSource(details: true), LocalTreeSource.idOf(folder));
}
