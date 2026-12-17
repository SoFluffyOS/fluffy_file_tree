import 'package:fluffy_file_tree/fluffy_file_tree.dart';

/// Sample data, since a browser cannot list folders.
(FileTreeSource, String) openSource(List<String> args) {
  final source = MemoryTreeSource({
    'lib': {
      'src': {
        for (final name in ['controller', 'entry', 'natural', 'source', 'view'])
          '$name.dart': '',
      },
      'fluffy_file_tree.dart': '',
    },
    'test': {for (var i = 1; i <= 120; i++) 'case_$i.dart': ''},
    'example': {
      'lib': {'main.dart': ''},
    },
    '.gitignore': '',
    'CHANGELOG.md': '',
    'LICENSE': '',
    'README.md': '',
    'pubspec.yaml': '',
  });
  return (source, '/');
}
