// Times the controller on large trees. Run with:
//
//   flutter test benchmark/tree_benchmark.dart
//
// flutter test runs unoptimized (JIT, debug) code, so release builds are
// faster than these numbers.
import 'package:fluffy_file_tree/fluffy_file_tree.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

double _ms(Stopwatch watch, [int runs = 1]) =>
    watch.elapsedMicroseconds / 1000 / runs;

void _report(String what, double ms) =>
    // ignore: avoid_print
    print('${what.padRight(48)} ${ms.toStringAsFixed(2).padLeft(9)} ms');

void main() {
  test('controller', () async {
    // One folder of 50,000 entries with numbered names, listed and sorted.
    final flat = MemoryTreeSource({
      for (var i = 50000; i > 0; i--) 'file $i.txt': '',
    });
    var watch = Stopwatch()..start();
    final big = FileTreeController(source: flat, rootId: '/', watch: false);
    await big.ready;
    _report('List and sort 50,000 entries', _ms(watch));
    big.dispose();

    // 100 folders of 1,000 files: 100,100 rows once all are open.
    final wide = MemoryTreeSource({
      for (var f = 0; f < 100; f++)
        'folder $f': {for (var i = 0; i < 1000; i++) 'file $i.dart': ''},
    });
    final tree = FileTreeController(
      source: wide,
      rootId: '/',
      watch: false,
      maxLoadedNodes: 200000,
    );
    await tree.ready;
    watch = Stopwatch()..start();
    await tree.expandAll([for (var f = 0; f < 100; f++) '/folder $f']);
    _report('Open 100 folders into 100,100 rows', _ms(watch));

    final middle = tree.nodeOf('/folder 50')!;
    const runs = 200;
    watch = Stopwatch()..start();
    for (var i = 0; i < runs; i++) {
      tree.collapse(middle);
      await tree.expand(middle);
    }
    _report('Close and reopen a folder in 100,100 rows', _ms(watch, runs));

    watch = Stopwatch()..start();
    tree.filter = 'file 99';
    _report('Filter 100,100 rows', _ms(watch));
    final matches = tree.rows.length;
    watch = Stopwatch()..start();
    tree.filter = '';
    _report('Clear the filter ($matches rows matched)', _ms(watch));

    watch = Stopwatch()..start();
    tree.selectAll();
    _report('Select all 100,100 rows', _ms(watch));

    watch = Stopwatch()..start();
    tree.collapseAll();
    _report('Close every folder', _ms(watch));
    tree.dispose();
  });

  testWidgets('view', (t) async {
    final source = MemoryTreeSource({
      for (var f = 0; f < 100; f++)
        'folder $f': {for (var i = 0; i < 1000; i++) 'file $i.dart': ''},
    });
    late FileTreeController tree;
    await t.runAsync(() async {
      tree = FileTreeController(
        source: source,
        rootId: '/',
        watch: false,
        maxLoadedNodes: 200000,
      );
      await tree.ready;
      await tree.expandAll([for (var f = 0; f < 100; f++) '/folder $f']);
    });
    var watch = Stopwatch()..start();
    await t.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: FileTreeView(controller: tree),
      ),
    );
    _report('First frame over 100,100 rows', _ms(watch));

    final scroll = t.state<ScrollableState>(find.byType(Scrollable)).position;
    const frames = 100;
    watch = Stopwatch()..start();
    for (var i = 1; i <= frames; i++) {
      scroll.jumpTo(i * 997.0);
      await t.pump();
    }
    _report('Frame while jumping through the rows', _ms(watch, frames));
    tree.dispose();
  });
}
