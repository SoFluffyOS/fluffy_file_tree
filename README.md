# fluffy_file_tree

A fast file and folder tree for Flutter. It loads folders when they open,
draws only the rows on screen, and stays quick with 100,000 rows open. It
works with a mouse, keyboard, touch and screen readers.

<img src="https://raw.githubusercontent.com/SoFluffyOS/fluffy_file_tree/main/doc/screenshots/tree.webp" alt="A file tree with open folders, indent guides and three selected files" width="460">

- **Lazy and virtualized.** Folders list their contents the first time they
  open. Rows have a fixed height, and only the visible ones are built.
- **Live.** Open folders follow changes on disk. Bursts of changes are
  batched into one reload, and reloads never pile up.
- **State that survives.** Reloading keeps open folders, the selection and
  the focused row. Save `expandedIds` and pass them to `expandAll` to
  restore the tree later.
- **Desktop input.** Click, Ctrl/Cmd-click and Shift-click selection,
  double-click to open, right-click menus, full keyboard navigation and
  type-to-find.
- **Touch input.** Tap to open, long-press to select several rows, and rows
  sized for fingers on phones.
- **Drag and drop.** Drag a selection onto a folder; closed folders open
  when you hover over them, and the list scrolls near its edges.
- **Sticky folders.** Open folders stay pinned at the top while you scroll
  through their contents.
- **Filter.** Filter the loaded rows by name and highlight the matches.
- **Any storage.** Implement `FileTreeSource` for a disk, an archive, a
  server or an in-memory model. A local disk source and a memory source
  come with the package.
- **No Material or Cupertino.** It depends only on the widgets library, so
  it fits any design system. Every color and size is themable.

## Getting started

```sh
flutter pub add fluffy_file_tree
```

```dart
import 'package:fluffy_file_tree/fluffy_file_tree.dart';
import 'package:fluffy_file_tree/io.dart';

class ProjectTree extends StatefulWidget {
  const ProjectTree({super.key, required this.folder});

  final String folder;

  @override
  State<ProjectTree> createState() => _ProjectTreeState();
}

class _ProjectTreeState extends State<ProjectTree> {
  late final tree = FileTreeController(
    source: const LocalTreeSource(),
    rootId: LocalTreeSource.idOf(widget.folder),
  );

  @override
  void dispose() {
    tree.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FileTreeView(
    controller: tree,
    onOpen: (entry) => print('Open ${entry.id}'),
    onContextMenu: (entries, position) => showMyMenu(entries, position),
    onDrop: (entries, folder, {required copy}) =>
        copy ? copyInto(entries, folder) : moveInto(entries, folder),
  );
}
```

`package:fluffy_file_tree/io.dart` uses `dart:io`, so it is not available
on the web. Everything else is. See [example/](example/) for a complete
app.

## The controller

`FileTreeController` holds the tree's state, and the view shows it. You can
drive it from your own code too:

```dart
await tree.ready;                       // The root has been listed.
await tree.reveal('/project/lib/a.dart'); // Open its folders and select it.
tree.filter = 'test';                   // Filter the loaded rows.
tree.showHidden = true;                 // Show dot files and hidden items.
tree.sort = (a, b) => compareNatural(b.name, a.name); // Z to A.
tree.refresh('/project/lib');           // List a folder again.

final saved = tree.expandedIds;         // Save the open folders...
await tree.expandAll(saved);            // ...and open them again later.

tree.selection;        // Selected IDs.
tree.selectedEntries;  // Selected entries, in row order.
tree.rows;             // Visible rows, top to bottom.
```

By default folders come first, then files, each in natural order
("file 2" before "file 10"). A custom `sort` replaces that order entirely.

The filter only searches folders that have been loaded. Folders you never
opened are not listed just to filter them.

The controller keeps at most `maxLoadedNodes` entries in memory (50,000 by
default). When there are more, it forgets the contents of the largest
closed folders that hold no selection; they load again when opened.

## Your own source

```dart
class ServerSource extends FileTreeSource {
  @override
  Future<List<FileTreeEntry>> list(String folderId) async {
    final items = await api.list(folderId);
    return [
      for (final item in items)
        FileTreeEntry(
          id: item.path,
          name: item.name,
          isFolder: item.isDirectory,
          size: item.size,
          data: item, // Anything you want back later.
        ),
    ];
  }

  @override
  Future<FileTreeEntry> stat(String id) async => /* the root's entry */;

  // Optional: lets reveal() open the folders above an entry.
  @override
  String? parentOf(String id) => /* the parent folder's ID */;

  // Optional: keeps open folders up to date.
  @override
  Stream<FileTreeChange>? watch(String folderId) => api.changes(folderId);
}
```

Throw from `list` to show an error for that folder. The tree shows
"Couldn't open" in the folder's row, and opening the folder again tries
again.

`MemoryTreeSource` builds a tree from nested maps, which is handy for tests
and demos.

## Keys

| Key | Action |
| --- | --- |
| Up / Down | Move to the previous or next row |
| Shift + Up / Down | Extend the selection |
| Ctrl + Up / Down (Cmd on macOS) | Move focus without selecting |
| Page Up / Page Down, Home / End | Move by a page, or to the first or last row |
| Right | Open a folder, or move to its first child |
| Left | Close a folder, or move to its parent |
| Enter | Open a file, or open or close a folder |
| Space | Select the focused row; with Ctrl, add or remove it |
| Ctrl + A (Cmd on macOS) | Select all rows |
| `*` | Open every folder inside the focused folder |
| Escape | Clear the selection, then the filter |
| Shift + F10, Menu key | Open the context menu |
| Letters | Jump to the next row whose name starts with what you typed |

Left and Right swap in right-to-left layouts.

## Mouse and touch

With a mouse, a click selects, Ctrl/Cmd-click adds or removes a row, and
Shift-click selects a range. A double-click opens a file or opens or
closes a folder; set `openOnSingleClick` to open files with one click.
Clicking a chevron only opens or closes its folder.

With touch, a tap opens a file or opens or closes a folder. A long press
starts selecting: taps then add or remove rows until nothing is selected.

## Filtering

<img src="https://raw.githubusercontent.com/SoFluffyOS/fluffy_file_tree/main/doc/screenshots/filter.webp" alt="The tree filtered by st, with matching letters highlighted" width="460">

Matching rows show with the folders above them, and the matching part of
each name is highlighted.

## Theming

Wrap the tree in a `FileTreeTheme`. Anything you leave out comes from the
ambient text style and brightness.

```dart
FileTreeTheme(
  data: FileTreeThemeData(
    rowHeight: 28,
    indent: 12,
    selection: Color(0x332563EB),
    folderColor: Color(0xFF8B5CF6),
    stickyFolders: 3,
    iconBuilder: (context, node, open) => MyFileIcon(node.entry),
  ),
  child: FileTreeView(controller: tree),
)
```

Use `trailingBuilder` to add badges such as a git status, or `rowBuilder`
to wrap or replace a row entirely.

## Performance

Measured with `flutter test benchmark/tree_benchmark.dart` on an AMD Ryzen
9 7945HX. `flutter test` runs unoptimized code, so release builds are
faster.

| Task | Time |
| --- | --- |
| List and sort a folder of 50,000 entries | 57 ms |
| Open 100 folders into 100,100 rows | 93 ms |
| Close and reopen a folder in 100,100 rows | 0.4 ms |
| Filter 100,100 rows | 16 ms |
| Select all 100,100 rows | 10 ms |
| A frame while jumping through 100,100 rows | 11 ms |

Opening or closing a folder splices its rows in or out of the list instead
of rebuilding it.

## Platforms

The tree works on Android, iOS, Linux, macOS, Windows and the web.
`LocalTreeSource` works everywhere except the web; on Windows it also hides
items with the Hidden attribute.

## License

MIT. See [LICENSE](LICENSE).
