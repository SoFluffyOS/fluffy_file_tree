import 'package:fluffy_file_tree/fluffy_file_tree.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, Object?> sample() => {
  'src': {
    'app': {'main.dart': 'x', 'app.dart': 'x'},
    'util.dart': 'x',
  },
  'docs': {'guide.md': 'x'},
  'README.md': 'x',
  'b.txt': 'x',
};

class Harness {
  final opened = <String>[];
  final menus = <List<String>>[];
  final drops = <String>[];
}

void main() {
  late MemoryTreeSource source;
  late FileTreeController tree;
  var made = false;
  late Harness log;

  setUp(() {
    source = MemoryTreeSource(sample());
    made = false;
    log = Harness();
  });

  tearDown(() {
    if (made) {
      tree.dispose();
    }
  });

  Future<void> mount(
    WidgetTester t, {
    bool singleClick = false,
    TextDirection direction = TextDirection.ltr,
    double textScale = 1,
    Size size = const Size(400, 600),
    FileTreeThemeData? theme,
    WidgetBuilder? empty,
    String rootId = '/',
    int maxLoaded = 50000,
    FileTreeRowBuilder? rowBuilder,
  }) async {
    // Made inside the test: a controller made in setUp loads outside the
    // test's fake clock, and awaiting it there stalls pumpAndSettle.
    if (made) {
      tree.dispose();
    }
    made = true;
    tree = FileTreeController(
      source: source,
      rootId: rootId,
      watch: false,
      maxLoadedNodes: maxLoaded,
    );
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    Widget view = FileTreeView(
      controller: tree,
      autofocus: true,
      rowBuilder: rowBuilder,
      openOnSingleClick: singleClick,
      emptyBuilder: empty,
      onOpen: (entry) => log.opened.add(entry.id),
      onContextMenu: (entries, _) =>
          log.menus.add([for (final e in entries) e.id]),
      onDrop: (entries, folder, {required copy}) => log.drops.add(
        '${[for (final e in entries) e.id].join(',')} -> ${folder.id}${copy ? ' copy' : ''}',
      ),
    );
    if (theme != null) {
      view = FileTreeTheme(data: theme, child: view);
    }
    await t.pumpWidget(
      MediaQuery(
        data: MediaQueryData(
          size: size,
          textScaler: TextScaler.linear(textScale),
        ),
        child: Directionality(
          textDirection: direction,
          child: DefaultTextStyle(
            style: const TextStyle(fontSize: 13, color: Color(0xff000000)),
            child: Overlay(
              key: ObjectKey(tree),
              initialEntries: [OverlayEntry(builder: (_) => view)],
            ),
          ),
        ),
      ),
    );
    await tree.ready;
    await t.pumpAndSettle();
  }

  Finder row(String id) => find.byKey(ValueKey(id));

  Future<void> click(WidgetTester t, String id, {bool twice = false}) async {
    await t.tap(row(id), kind: PointerDeviceKind.mouse);
    if (twice) {
      await t.pump(const Duration(milliseconds: 50));
      await t.tap(row(id), kind: PointerDeviceKind.mouse);
    }
    await t.pumpAndSettle();
  }

  Future<void> key(
    WidgetTester t,
    LogicalKeyboardKey key, {
    LogicalKeyboardKey? hold,
  }) async {
    if (hold != null) {
      await t.sendKeyDownEvent(hold);
    }
    await t.sendKeyEvent(key);
    if (hold != null) {
      await t.sendKeyUpEvent(hold);
    }
    await t.pumpAndSettle();
  }

  testWidgets('shows the top rows, folders first', (t) async {
    await mount(t);
    expect(find.text('docs'), findsOneWidget);
    final docsTop = t.getTopLeft(row('/docs')).dy;
    final readmeTop = t.getTopLeft(row('/README.md')).dy;
    expect(docsTop, lessThan(readmeTop));
  });

  testWidgets('a mouse selects, adds, extends and opens', (t) async {
    await mount(t);
    await click(t, '/docs');
    expect(tree.selection, {'/docs'});
    await t.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await click(t, '/b.txt');
    await t.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    expect(tree.selection, {'/docs', '/b.txt'});
    await t.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await click(t, '/README.md');
    await t.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    expect(tree.selection, {'/b.txt', '/README.md'});

    // A double-click opens a file and opens or closes a folder.
    await t.pump(const Duration(seconds: 1));
    await click(t, '/README.md', twice: true);
    expect(log.opened, ['/README.md']);
    await t.pump(const Duration(seconds: 1));
    await click(t, '/docs', twice: true);
    expect(tree.nodeOf('/docs')!.isExpanded, isTrue);
    expect(row('/docs/guide.md'), findsOneWidget);
  });

  testWidgets('the chevron opens a folder with one click', (t) async {
    await mount(t);
    final left = t.getTopLeft(row('/src'));
    await t.tapAt(left + const Offset(12, 12), kind: PointerDeviceKind.mouse);
    await t.pumpAndSettle();
    expect(tree.nodeOf('/src')!.isExpanded, isTrue);
    expect(tree.selection, isEmpty);
  });

  testWidgets('single-click mode opens files with one click', (t) async {
    await mount(t, singleClick: true);
    await click(t, '/b.txt');
    expect(log.opened, ['/b.txt']);
  });

  testWidgets('right-click reports the selection for a menu', (t) async {
    await mount(t);
    await click(t, '/docs');
    await t.tap(
      row('/b.txt'),
      buttons: kSecondaryMouseButton,
      kind: PointerDeviceKind.mouse,
    );
    await t.pumpAndSettle();
    expect(log.menus, [
      ['/b.txt'],
    ]);
  });

  testWidgets('keys move, open, close, select and find', (t) async {
    await mount(t);
    await key(t, LogicalKeyboardKey.arrowDown);
    expect(tree.focusedId, '/docs');
    await key(t, LogicalKeyboardKey.arrowDown);
    expect(tree.focusedId, '/src');
    await key(t, LogicalKeyboardKey.arrowRight);
    expect(tree.nodeOf('/src')!.isExpanded, isTrue);
    await key(t, LogicalKeyboardKey.arrowRight);
    expect(tree.focusedId, '/src/app');
    await key(t, LogicalKeyboardKey.arrowLeft);
    expect(tree.focusedId, '/src');
    await key(t, LogicalKeyboardKey.arrowLeft);
    expect(tree.nodeOf('/src')!.isExpanded, isFalse);

    await key(t, LogicalKeyboardKey.end);
    expect(tree.focusedId, '/README.md');
    await key(t, LogicalKeyboardKey.enter);
    expect(log.opened, ['/README.md']);
    await key(t, LogicalKeyboardKey.home, hold: LogicalKeyboardKey.shiftLeft);
    expect(tree.selection, hasLength(4));
    await key(t, LogicalKeyboardKey.escape);
    expect(tree.selection, isEmpty);
    await key(t, LogicalKeyboardKey.keyA, hold: LogicalKeyboardKey.controlLeft);
    expect(tree.selection, hasLength(4));

    // Typing finds rows by name.
    await t.sendKeyEvent(LogicalKeyboardKey.keyB);
    await t.pumpAndSettle();
    expect(tree.focusedId, '/b.txt');
    await t.pump(const Duration(seconds: 2));
    await t.sendKeyEvent(LogicalKeyboardKey.keyD);
    await t.pumpAndSettle();
    expect(tree.focusedId, '/docs');

    // * opens every folder inside the focused one.
    await key(t, LogicalKeyboardKey.arrowDown);
    await t.sendKeyEvent(LogicalKeyboardKey.numpadMultiply, character: '*');
    await t.pumpAndSettle();
    expect(tree.nodeOf('/src')!.isExpanded, isTrue);
    expect(tree.nodeOf('/src/app')!.isExpanded, isTrue);
  });

  testWidgets('arrow keys follow a right-to-left layout', (t) async {
    await mount(t, direction: TextDirection.rtl);
    await key(t, LogicalKeyboardKey.arrowDown);
    await key(t, LogicalKeyboardKey.arrowDown);
    await key(t, LogicalKeyboardKey.arrowLeft);
    expect(tree.nodeOf('/src')!.isExpanded, isTrue);
    await key(t, LogicalKeyboardKey.arrowRight);
    expect(tree.nodeOf('/src')!.isExpanded, isFalse);
  });

  testWidgets('touch: a tap opens, a long press starts selecting', (t) async {
    await mount(t);
    await t.tap(row('/docs'));
    await t.pumpAndSettle();
    expect(tree.nodeOf('/docs')!.isExpanded, isTrue);
    await t.tap(row('/b.txt'));
    await t.pumpAndSettle();
    expect(log.opened, ['/b.txt']);

    await t.longPress(row('/README.md'));
    await t.pumpAndSettle();
    expect(tree.selection, {'/README.md'});
    await t.tap(row('/b.txt'));
    await t.pumpAndSettle();
    expect(tree.selection, {'/README.md', '/b.txt'});
    expect(log.opened, ['/b.txt']);
    await t.tap(row('/b.txt'));
    await t.tap(row('/README.md'));
    await t.pumpAndSettle();
    expect(tree.selection, isEmpty);
    // With nothing selected, taps open again.
    await t.tap(row('/b.txt'));
    await t.pumpAndSettle();
    expect(log.opened, ['/b.txt', '/b.txt']);
  });

  testWidgets('dragging rows onto a folder drops them there', (t) async {
    await mount(t);
    expect(find.byWidgetPredicate((w) => w is Draggable), findsWidgets);
    await click(t, '/b.txt');
    final gesture = await t.startGesture(
      t.getCenter(row('/b.txt')),
      kind: PointerDeviceKind.mouse,
    );
    await gesture.moveBy(const Offset(0, -10));
    await t.pump();
    await gesture.moveTo(t.getCenter(row('/docs')));
    await t.pump();
    await gesture.up();
    await t.pumpAndSettle();
    expect(log.drops, ['/b.txt -> /docs']);
    // A folder never drops into itself.
    final self = await t.startGesture(
      t.getCenter(row('/docs')),
      kind: PointerDeviceKind.mouse,
    );
    await self.moveBy(const Offset(0, 10));
    await t.pump();
    await self.moveTo(t.getCenter(row('/docs')));
    await t.pump();
    await self.up();
    await t.pumpAndSettle();
    expect(log.drops, hasLength(1));
  });

  testWidgets('open folders stay pinned while their contents scroll', (
    t,
  ) async {
    source = MemoryTreeSource({
      'big': {for (var i = 0; i < 200; i++) 'file $i': 'x'},
      'after': 'x',
    });
    await mount(t, size: const Size(400, 300));
    await tree.expand(tree.nodeOf('/big')!);
    await t.pumpAndSettle();
    expect(find.text('big'), findsOneWidget);
    final list = find.byType(Scrollable);
    await t.drag(list, const Offset(0, -500));
    await t.pumpAndSettle();
    // The folder row scrolled away, but a pinned copy shows at the top.
    expect(row('/big'), findsNothing);
    expect(find.text('big'), findsOneWidget);
    await t.tap(find.text('big'), kind: PointerDeviceKind.mouse);
    await t.pumpAndSettle();
    expect(row('/big'), findsOneWidget);
    expect(tree.selection, {'/big'});
  });

  testWidgets('a huge tree builds only the rows on screen', (t) async {
    source = MemoryTreeSource({
      for (var f = 0; f < 50; f++)
        'dir $f': {for (var i = 0; i < 1000; i++) 'file $i': 'x'},
    });
    await mount(t, maxLoaded: 100000);
    for (var f = 0; f < 50; f++) {
      await tree.expand(tree.nodeOf('/dir $f')!);
    }
    await t.pumpAndSettle();
    expect(tree.rows, hasLength(50050));
    expect(find.byType(FileTreeRowContent).evaluate().length, lessThan(60));
  });

  testWidgets('rows tell screen readers what they are', (t) async {
    final semantics = t.ensureSemantics();
    await mount(t);
    expect(
      t.getSemantics(row('/src')),
      matchesSemantics(
        label: 'src, folder, level 1, 2 of 4',
        isSelected: false,
        hasSelectedState: true,
        hasExpandedState: true,
        isExpanded: false,
        hasTapAction: true,
        hasLongPressAction: true,
        isFocusable: true,
      ),
    );
    final data = t.getSemantics(row('/src')).getSemanticsData();
    expect(data.hasAction(SemanticsAction.expand), isTrue);
    semantics.dispose();
  });

  testWidgets('edge cases: last folder closes, empty root, failed root', (
    t,
  ) async {
    source = MemoryTreeSource({
      'only': {'one.txt': 'x'},
    });
    await mount(t);
    await click(t, '/only', twice: true);
    await click(t, '/only', twice: true);
    await t.pump(const Duration(seconds: 1));
    await click(t, '/only', twice: true);
    await t.pump(const Duration(seconds: 1));
    await click(t, '/only', twice: true);
    expect(tree.rows, hasLength(1));
    expect(t.takeException(), isNull);

    source = MemoryTreeSource({});
    await mount(t, empty: (_) => const Text('Nothing here'));
    expect(find.text('Nothing here'), findsOneWidget);

    source = MemoryTreeSource({}, rootId: '/x');
    await mount(t, rootId: '/missing');
    expect(find.text("Couldn't open this folder"), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
  });

  testWidgets('works without an Overlay, with dragging off', (t) async {
    await t.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: FileTreeView(
          controller: tree = FileTreeController(
            source: source,
            rootId: '/',
            watch: false,
          ),
          onDrop: (entries, folder, {required copy}) {},
        ),
      ),
    );
    made = true;
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    expect(find.byWidgetPredicate((w) => w is Draggable), findsNothing);
    await t.tap(row('/docs'), kind: PointerDeviceKind.mouse);
    await t.pump();
    expect(tree.selection, {'/docs'});
  });

  testWidgets('rows grow with the text size', (t) async {
    await mount(t, theme: const FileTreeThemeData(rowHeight: 24));
    final normal = t.getSize(row('/docs')).height;
    await mount(t, textScale: 2, theme: const FileTreeThemeData(rowHeight: 24));
    expect(t.getSize(row('/docs')).height, greaterThan(normal));
  });

  testWidgets('reveal scrolls a deep row into sight', (t) async {
    source = MemoryTreeSource({
      for (var f = 0; f < 60; f++)
        'dir $f': {
          'inner': {'deep.txt': 'x'},
        },
    });
    await mount(t, size: const Size(400, 300));
    expect(await tree.reveal('/dir 59/inner/deep.txt'), isTrue);
    await t.pumpAndSettle();
    expect(row('/dir 59/inner/deep.txt').hitTestable(), findsOneWidget);
  });

  Rect textOf(WidgetTester t, String name) => t.getRect(find.text(name));

  for (final leading in FileTreeLeading.values) {
    testWidgets('names line up with $leading', (t) async {
      await mount(t, theme: FileTreeThemeData(leading: leading));
      await tree.expand(tree.nodeOf('/src')!);
      await t.pumpAndSettle();
      expect(textOf(t, 'docs').left, textOf(t, 'README.md').left);
      expect(textOf(t, 'app').left, textOf(t, 'util.dart').left);
      expect(textOf(t, 'app').left, greaterThan(textOf(t, 'docs').left));
      final chevrons = find.byType(ChevronIcon).evaluate().length;
      final folderIcons = find.byType(FolderIcon).evaluate().length;
      switch (leading) {
        case FileTreeLeading.icon:
          expect(chevrons, 0);
          expect(folderIcons, 3);
        case FileTreeLeading.chevron:
          expect(chevrons, 3);
          expect(folderIcons, 0);
        case FileTreeLeading.chevronAndIcon:
          expect(chevrons, 3);
          expect(folderIcons, 3);
      }
    });
  }

  testWidgets('custom rows get the row state and keep the input', (t) async {
    final seen = <String, FileTreeRowDetails>{};
    await mount(
      t,
      rowBuilder: (context, details) {
        seen[details.node.id] = details;
        if (details.node.isFolder) {
          return FileTreeRowContent(
            details,
            nameStyle: const TextStyle(fontStyle: FontStyle.italic),
            trailing: const Text('badge'),
          );
        }
        return Text('custom ${details.node.name}');
      },
    );
    expect(find.text('custom README.md'), findsOneWidget);
    expect(find.text('badge'), findsNWidgets(2));
    await click(t, '/README.md');
    expect(tree.selection, {'/README.md'});
    expect(seen['/README.md']?.isSelected, isTrue);
    expect(seen['/README.md']?.isFocused, isTrue);
    expect(seen['/README.md']?.isTreeFocused, isTrue);
    await click(t, '/README.md', twice: true);
    expect(log.opened, ['/README.md']);
    expect(seen['/docs']?.slotStart, 6);
    expect(seen['/docs']?.nameStart, 6 + 16 + 6);
  });

  testWidgets('renaming in the row: type, check, commit, cancel', (t) async {
    await mount(t);
    final renamed = tree.startRename(
      '/b.txt',
      check: (name) => switch (name) {
        'README.md' => 'That name is taken',
        _ => null,
      },
    );
    await t.pumpAndSettle();
    final field = find.byType(EditableText);
    expect(field, findsOneWidget);
    final editable = t.widget<EditableText>(field);
    expect(editable.controller.text, 'b.txt');
    // The name without its extension starts selected.
    expect(editable.controller.selection.end, 1);
    await t.sendKeyEvent(LogicalKeyboardKey.keyR);
    await t.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await t.pumpAndSettle();
    expect(tree.focusedId, '/b.txt');
    expect(tree.edit, isNotNull);

    // Letters go to the field, not to type-to-find.
    await t.enterText(field, 'README.md');
    await t.pumpAndSettle();
    expect(find.text('That name is taken'), findsOneWidget);
    await t.testTextInput.receiveAction(TextInputAction.done);
    await t.pumpAndSettle();
    expect(tree.edit, isNotNull);

    await t.enterText(field, 'c.txt');
    await t.testTextInput.receiveAction(TextInputAction.done);
    await t.pumpAndSettle();
    expect(await renamed, 'c.txt');
    expect(find.byType(EditableText), findsNothing);
    // Focus returns to the tree, so arrows move rows again.
    await key(t, LogicalKeyboardKey.arrowUp);
    expect(tree.focusedId, '/src');

    final cancelled = tree.startRename('/docs');
    await t.pumpAndSettle();
    await key(t, LogicalKeyboardKey.escape);
    expect(await cancelled, isNull);
    expect(find.byType(EditableText), findsNothing);
  });

  testWidgets('creating shows a field in a new row', (t) async {
    await mount(t);
    final created = tree.startCreate('/docs', isFolder: false);
    await t.pumpAndSettle();
    final field = find.byType(EditableText);
    expect(field, findsOneWidget);
    expect(t.widget<EditableText>(field).controller.text, isEmpty);
    // The draft row sits inside docs, after its folders.
    final draftTop = t.getTopLeft(field).dy;
    expect(draftTop, greaterThan(t.getTopLeft(row('/docs')).dy));
    expect(draftTop, lessThan(t.getTopLeft(row('/docs/guide.md')).dy));

    await t.enterText(field, 'notes.md');
    await t.testTextInput.receiveAction(TextInputAction.done);
    await t.pumpAndSettle();
    expect(await created, 'notes.md');
    expect(tree.rows.where((node) => node.isDraft), isEmpty);
  });
}
