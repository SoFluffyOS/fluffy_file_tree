import 'dart:async';

import 'package:fluffy_file_tree/fluffy_file_tree.dart';
import 'package:flutter_test/flutter_test.dart';

/// Counts listings and can hold them, like a slow disk.
class CountingSource extends MemoryTreeSource {
  CountingSource(super.tree);

  final listed = <String>[];
  Completer<void>? hold;
  Object? failNext;

  @override
  Future<List<FileTreeEntry>> list(String folderId) async {
    listed.add(folderId);
    if (hold case final gate?) {
      await gate.future;
    }
    if (failNext case final error?) {
      failNext = null;
      throw error;
    }
    return super.list(folderId);
  }
}

Map<String, Object?> sample() => {
  'src': {
    'app': {'main.dart': 'x', 'app.dart': 'x'},
    'util 10.dart': 'x',
    'util 2.dart': 'x',
  },
  'docs': {'guide.md': 'x'},
  '.git': {'HEAD': 'x'},
  'README.md': 'x',
  'b.txt': 'x',
};

List<String> names(FileTreeController tree) => [
  for (final node in tree.rows) '${'  ' * node.depth}${node.name}',
];

void main() {
  late CountingSource source;
  late FileTreeController tree;

  setUp(() {
    source = CountingSource(sample());
    tree = FileTreeController(source: source, rootId: '/', watch: false);
  });

  tearDown(() => tree.dispose());

  test(
    'loads the root, folders first in natural order, hidden left out',
    () async {
      await tree.ready;
      expect(names(tree), ['docs', 'src', 'b.txt', 'README.md']);
      expect(source.listed, ['/']);
      tree.showHidden = true;
      expect(names(tree).first, '.git');
    },
  );

  test('opening and closing a folder changes only its rows', () async {
    await tree.ready;
    final src = tree.nodeOf('/src')!;
    await tree.expand(src);
    expect(names(tree), [
      'docs',
      'src',
      '  app',
      '  util 2.dart',
      '  util 10.dart',
      'b.txt',
      'README.md',
    ]);
    await tree.expand(tree.nodeOf('/src/app')!);
    expect(names(tree)[3], '    app.dart');
    expect(
      [for (final node in tree.rows) node.row],
      [for (var i = 0; i < 9; i++) i],
    );

    tree.collapse(src);
    expect(names(tree), ['docs', 'src', 'b.txt', 'README.md']);
    expect(tree.nodeOf('/src/app')!.row, -1);

    // Reopening shows the open subfolder again from what was loaded.
    await tree.expand(src);
    expect(names(tree), contains('    main.dart'));
  });

  test(
    'a reload keeps open folders and the selection, and drops what left',
    () async {
      await tree.ready;
      await tree.expand(tree.nodeOf('/src')!);
      final app = tree.nodeOf('/src/app')!;
      await tree.expand(app);
      tree.select('/src/app/main.dart');
      tree.select('/b.txt', toggle: true);

      source.remove('b.txt');
      source.put('src/new.dart', 'x');
      await tree.refresh();
      await tree.refresh('/src');
      expect(identical(tree.nodeOf('/src/app'), app), isTrue);
      expect(app.isExpanded, isTrue);
      expect(names(tree), containsAll(['    main.dart', '  new.dart']));
      expect(names(tree), isNot(contains('b.txt')));
      expect(tree.selection, {'/src/app/main.dart'});
    },
  );

  test('reloads asked for during a slow load become one more load', () async {
    await tree.ready;
    source.listed.clear();
    final gate = source.hold = Completer<void>();
    final first = tree.refresh();
    for (var i = 0; i < 5; i++) {
      unawaited(tree.refresh());
    }
    expect(source.listed, ['/']);
    source.hold = null;
    gate.complete();
    await first;
    expect(source.listed, ['/', '/']);
  });

  test('a failed folder reports why and loads on retry', () async {
    await tree.ready;
    source.failNext = StateError('denied');
    final docs = tree.nodeOf('/docs')!;
    await tree.expand(docs);
    expect(docs.error, isA<StateError>());
    expect(docs.children, isEmpty);
    await tree.refresh('/docs');
    expect(docs.error, isNull);
    expect(names(tree), contains('  guide.md'));
  });

  test('a late listing for a folder that went away is dropped', () async {
    await tree.ready;
    final docs = tree.nodeOf('/docs')!;
    final gate = source.hold = Completer<void>();
    final opening = tree.expand(docs);
    source.hold = null;
    source.remove('docs');
    await tree.refresh();
    gate.complete();
    await opening;
    expect(docs.isDisposed, isTrue);
    expect(names(tree), isNot(contains('docs')));
  });

  test('filter shows matches with the folders above them', () async {
    await tree.ready;
    await tree.expand(tree.nodeOf('/src')!);
    await tree.expand(tree.nodeOf('/src/app')!);
    tree.collapse(tree.nodeOf('/src')!);
    tree.filter = 'MAIN';
    expect(names(tree), ['src', '  app', '    main.dart']);
    expect(tree.nodeOf('/src/app/main.dart')!.matchesFilter, isTrue);
    tree.filter = '';
    expect(names(tree), ['docs', 'src', 'b.txt', 'README.md']);
  });

  test('selection: click, toggle, range from the anchor, all', () async {
    await tree.ready;
    tree.select('/docs');
    tree.select('/README.md', extend: true);
    expect(tree.selection, {'/docs', '/src', '/b.txt', '/README.md'});
    tree.select('/src', toggle: true);
    expect(tree.selection, {'/docs', '/b.txt', '/README.md'});
    tree.select('/b.txt');
    expect(tree.selection, {'/b.txt'});
    tree.selectAll();
    expect(tree.selection, hasLength(4));
    expect(tree.selectedEntries.map((e) => e.name), [
      'docs',
      'src',
      'b.txt',
      'README.md',
    ]);
  });

  test('reveal opens the folders above an entry and selects it', () async {
    final revealed = <String>[];
    tree.revealRequests.listen((node) => revealed.add(node.id));
    expect(await tree.reveal('/src/app/main.dart'), isTrue);
    expect(names(tree), contains('    main.dart'));
    expect(tree.selection, {'/src/app/main.dart'});
    await Future<void>.delayed(Duration.zero);
    expect(revealed, ['/src/app/main.dart']);
  });

  test('saved open folders open again', () async {
    await tree.expandAll({'/src', '/src/app'});
    final saved = tree.expandedIds;
    expect(saved, {'/src', '/src/app'});
    final again = FileTreeController(source: source, rootId: '/', watch: false);
    addTearDown(again.dispose);
    await again.expandAll(saved);
    expect(names(again), names(tree));
  });

  test(
    'collapsed folders give up their children past the memory limit',
    () async {
      final big = CountingSource({
        for (var f = 0; f < 5; f++)
          'folder $f': {for (var i = 0; i < 100; i++) 'file $i': 'x'},
      });
      final limited = FileTreeController(
        source: big,
        rootId: '/',
        watch: false,
        maxLoadedNodes: 250,
      );
      addTearDown(limited.dispose);
      await limited.ready;
      for (var f = 0; f < 5; f++) {
        final folder = limited.nodeOf('/folder $f')!;
        await limited.expand(folder);
        limited.collapse(folder);
      }
      expect(limited.loadedCount, lessThanOrEqualTo(250));
      // A dropped folder loads again when it opens.
      final first = limited.nodeOf('/folder 0')!;
      expect(first.isLoaded, isFalse);
      await limited.expand(first);
      expect(first.children, hasLength(100));
    },
  );

  test('watched changes are batched into one reload of each folder', () async {
    final watched = FileTreeController(
      source: source,
      rootId: '/',
      quietPeriod: const Duration(milliseconds: 20),
    );
    addTearDown(watched.dispose);
    await watched.ready;
    source.listed.clear();
    for (var i = 0; i < 10; i++) {
      source.put('new $i.txt', 'x');
    }
    await Future<void>.delayed(const Duration(milliseconds: 60));
    expect(source.listed, ['/']);
    expect(names(watched), contains('new 9.txt'));
  });

  test(
    'changes that keep coming still reload at least once a second',
    () async {
      final watched = FileTreeController(
        source: source,
        rootId: '/',
        quietPeriod: const Duration(milliseconds: 50),
        longestWait: const Duration(milliseconds: 120),
      );
      addTearDown(watched.dispose);
      await watched.ready;
      source.listed.clear();
      for (var i = 0; i < 12; i++) {
        source.put('busy $i.txt', 'x');
        await Future<void>.delayed(const Duration(milliseconds: 25));
      }
      expect(source.listed, isNotEmpty);
    },
  );

  test('opening a folder in a 100,000-row tree stays cheap', () async {
    final huge = MemoryTreeSource({
      for (var f = 0; f < 100; f++)
        'dir $f': {for (var i = 0; i < 1000; i++) 'file $i': 'x'},
    });
    final big = FileTreeController(
      source: huge,
      rootId: '/',
      watch: false,
      maxLoadedNodes: 200000,
    );
    addTearDown(big.dispose);
    await big.ready;
    for (var f = 0; f < 100; f++) {
      await big.expand(big.nodeOf('/dir $f')!);
    }
    expect(big.rows, hasLength(100100));
    final folder = big.nodeOf('/dir 50')!;
    final clock = Stopwatch()..start();
    for (var i = 0; i < 20; i++) {
      big.collapse(folder);
      await big.expand(folder);
    }
    // Twenty closes and opens near the middle of 100,000 rows.
    expect(clock.elapsedMilliseconds, lessThan(200));
    expect(big.rows, hasLength(100100));
  });

  group('naming', () {
    test('a rename completes with the name typed', () async {
      await tree.ready;
      final names = tree.startRename('/b.txt');
      expect(tree.edit?.node.id, '/b.txt');
      expect(tree.edit?.isNew, isFalse);
      expect(tree.selection, {'/b.txt'});
      expect(tree.commitEdit('  c.txt '), isNull);
      expect(await names, 'c.txt');
      expect(tree.edit, isNull);
    });

    test('a check refuses names and keeps editing', () async {
      await tree.ready;
      final names = tree.startRename(
        '/b.txt',
        check: (name) => switch (name) {
          'README.md' => 'Taken',
          _ => null,
        },
      );
      expect(tree.edit?.check('README.md'), 'Taken');
      expect(tree.commitEdit('README.md'), 'Taken');
      expect(tree.edit, isNotNull);
      expect(tree.commitEdit('ok.txt'), isNull);
      expect(await names, 'ok.txt');
    });

    test('empty, unchanged, cancelled and replaced edits give null', () async {
      await tree.ready;
      final empty = tree.startRename('/b.txt');
      tree.commitEdit('   ');
      expect(await empty, isNull);

      final unchanged = tree.startRename('/b.txt');
      tree.commitEdit('b.txt');
      expect(await unchanged, isNull);

      final cancelled = tree.startRename('/b.txt');
      tree.cancelEdit();
      expect(await cancelled, isNull);

      final replaced = tree.startRename('/b.txt');
      final next = tree.startRename('/README.md');
      expect(await replaced, isNull);
      expect(tree.edit?.node.id, '/README.md');
      tree.cancelEdit();
      expect(await next, isNull);
    });

    test('creating shows a draft row in the opened folder', () async {
      await tree.ready;
      final file = tree.startCreate('/src', isFolder: false);
      await pumpEventQueue();
      expect(tree.nodeOf('/src')!.isExpanded, isTrue);
      // New files go first among files, new folders first of all.
      expect(names(tree), [
        'docs',
        'src',
        '  app',
        '  ',
        '  util 2.dart',
        '  util 10.dart',
        'b.txt',
        'README.md',
      ]);
      final draft = tree.rows[3];
      expect(draft.isDraft, isTrue);
      expect(tree.nodeOf(draft.id), isNull);
      tree.selectAll();
      expect(tree.selection, isNot(contains(draft.id)));
      expect(tree.commitEdit('new.dart'), isNull);
      expect(await file, 'new.dart');
      expect(tree.rows.where((row) => row.isDraft), isEmpty);

      final folder = tree.startCreate('/', isFolder: true);
      await pumpEventQueue();
      expect(tree.rows.first.isDraft, isTrue);
      tree.cancelEdit();
      expect(await folder, isNull);
      expect(tree.rows.first.id, '/docs');
    });

    test('closing the folder of a draft cancels it', () async {
      await tree.ready;
      final created = tree.startCreate('/src', isFolder: true);
      await pumpEventQueue();
      tree.collapse(tree.nodeOf('/src')!);
      expect(await created, isNull);
      expect(tree.rows.where((row) => row.isDraft), isEmpty);
    });

    test('a draft survives filtering and reloads', () async {
      await tree.ready;
      final created = tree.startCreate('/src', isFolder: false);
      await pumpEventQueue();
      await tree.refresh('/src');
      expect(tree.rows.where((row) => row.isDraft), hasLength(1));
      tree.showHidden = true;
      expect(tree.rows.where((row) => row.isDraft), hasLength(1));
      tree.cancelEdit();
      expect(await created, isNull);
    });
  });

  test('files with nested files open like folders', () async {
    final nesting = _NestingSource();
    final nested = FileTreeController(
      source: nesting,
      rootId: '/',
      watch: false,
    );
    addTearDown(nested.dispose);
    await nested.ready;
    expect(names(nested), ['lib', 'main.dart']);
    final main = nested.nodeOf('/main.dart')!;
    expect(main.isFolder, isFalse);
    expect(main.isExpandable, isTrue);
    await nested.expand(main);
    expect(names(nested), ['lib', 'main.dart', '  main.g.dart']);
    expect(nesting.listed, ['/', '/main.dart']);
    expect(nested.expandedIds, {'/main.dart'});
  });
}

/// Nests `main.g.dart` under `main.dart`, as an editor's file nesting does.
class _NestingSource extends FileTreeSource {
  final listed = <String>[];

  @override
  Future<List<FileTreeEntry>> list(String folderId) async {
    listed.add(folderId);
    return switch (folderId) {
      '/' => const [
        FileTreeEntry(id: '/lib', name: 'lib', isFolder: true),
        FileTreeEntry(
          id: '/main.dart',
          name: 'main.dart',
          isFolder: false,
          isExpandable: true,
        ),
      ],
      '/main.dart' => const [
        FileTreeEntry(id: '/main.g.dart', name: 'main.g.dart', isFolder: false),
      ],
      _ => const [],
    };
  }

  @override
  Future<FileTreeEntry> stat(String id) async =>
      FileTreeEntry(id: id, name: id, isFolder: true);
}
