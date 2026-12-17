@TestOn('vm')
library;

import 'dart:async';
import 'dart:io';

import 'package:fluffy_file_tree/fluffy_file_tree.dart';
import 'package:fluffy_file_tree/io.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory temp;
  late String root;
  const source = LocalTreeSource(details: true);

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('fluffy_file_tree_');
    root = LocalTreeSource.idOf(temp.path);
    await Directory(p.join(root, 'src', 'app')).create(recursive: true);
    await File(
      p.join(root, 'src', 'main.dart'),
    ).writeAsString('void main() {}');
    await File(p.join(root, 'README.md')).writeAsString('# Hi');
    await File(p.join(root, '.env')).writeAsString('');
  });

  tearDown(() async {
    if (await temp.exists()) {
      await temp.delete(recursive: true);
    }
  });

  test('lists a folder with kinds, sizes and hidden names', () async {
    final entries = await source.list(root);
    final byName = {for (final entry in entries) entry.name: entry};
    expect(byName.keys, unorderedEquals(['src', 'README.md', '.env']));
    expect(byName['src']!.isFolder, isTrue);
    expect(byName['src']!.id, p.join(root, 'src'));
    expect(byName['README.md']!.size, 4);
    expect(byName['README.md']!.modified, isNotNull);
    expect(byName['.env']!.isHidden, isTrue);
    expect(byName['README.md']!.isHidden, isFalse);

    final top = await source.stat(root);
    expect(top.isFolder, isTrue);
    expect(top.name, p.basename(root));
    expect(source.parentOf(p.join(root, 'src', 'app')), p.join(root, 'src'));
    expect(source.parentOf(p.rootPrefix(root)), isNull);
    await expectLater(
      source.stat(p.join(root, 'missing')),
      throwsA(isA<FileSystemException>()),
    );
  });

  test('hides items Windows marks as hidden', () async {
    final secret = p.join(root, 'secret.txt');
    await File(secret).writeAsString('x');
    await Process.run('attrib', ['+h', secret]);
    final entries = await source.list(root);
    expect(entries.firstWhere((e) => e.name == 'secret.txt').isHidden, isTrue);
    expect((await source.stat(p.rootPrefix(root))).isHidden, isFalse);
  }, skip: Platform.isWindows ? false : 'Windows only');

  test('a tree over real folders loads, reveals and follows changes', () async {
    final tree = FileTreeController(
      source: source,
      rootId: root,
      quietPeriod: const Duration(milliseconds: 50),
    );
    addTearDown(tree.dispose);
    await tree.ready;
    expect([for (final row in tree.rows) row.name], ['src', 'README.md']);

    expect(await tree.reveal(p.join(root, 'src', 'main.dart')), isTrue);
    expect(tree.selection, {p.join(root, 'src', 'main.dart')});

    final changed = Completer<void>();
    void onChange() {
      if (tree.nodeOf(p.join(root, 'src', 'new.txt')) != null &&
          !changed.isCompleted) {
        changed.complete();
      }
    }

    tree.addListener(onChange);
    await File(p.join(root, 'src', 'new.txt')).writeAsString('x');
    await changed.future.timeout(const Duration(seconds: 10));
    tree.removeListener(onChange);
    expect(
      [for (final row in tree.rows) row.name],
      ['src', 'app', 'main.dart', 'new.txt', 'README.md'],
    );
  });
}
