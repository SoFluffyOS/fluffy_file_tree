<h1 align="center">fluffy_file_tree</h1>

<p align="center">
  <b>A fast file tree for Flutter. 100,000 rows, any storage, your own look.</b>
</p>

<p align="center">
  <a href="https://pub.dev/packages/fluffy_file_tree"><img src="https://img.shields.io/pub/v/fluffy_file_tree?logo=dart" alt="pub package"></a>
  <a href="https://github.com/SoFluffyOS/fluffy_file_tree/blob/main/LICENSE"><img src="https://img.shields.io/badge/license-MIT-blue" alt="License: MIT"></a>
  <img src="https://img.shields.io/badge/Flutter-3.38%2B-02569B?logo=flutter" alt="Flutter 3.38 or later">
  <img src="https://img.shields.io/badge/platforms-Android%20%7C%20iOS%20%7C%20Linux%20%7C%20macOS%20%7C%20Web%20%7C%20Windows-informational" alt="Platforms: Android, iOS, Linux, macOS, Web, Windows">
  <a href="https://github.com/sponsors/simonpham"><img src="https://img.shields.io/badge/sponsor-%E2%9D%A4-db61a2" alt="Sponsor"></a>
</p>

Hi folks 👋

Your app shows files: an editor, a file manager, a sync tool, a server browser. Drawing nested rows is the easy part. Then come the hard parts: loading folders only when they open, staying smooth with a huge project open, Shift-click and Ctrl-click, keyboard and touch, drag and drop, renaming in place, and following changes on disk.

**fluffy_file_tree** does all of that, so you only decide where the files come from and how the rows look.

- ⚡ **Fast.** Folders load when they open, only visible rows are built, and opening a folder in a 100,000-row tree takes under a millisecond.
- 🎨 **Your own look.** Restyle the default row, or draw every row yourself and keep all the input handling. No Material or Cupertino needed.
- 🗂️ **Any storage.** The local disk comes built in. A server, an archive or a database is one small class away.

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="https://raw.githubusercontent.com/SoFluffyOS/fluffy_file_tree/main/doc/screenshots/tree-dark.webp">
    <img src="https://raw.githubusercontent.com/SoFluffyOS/fluffy_file_tree/main/doc/screenshots/tree.webp" alt="A file tree with open folders, indent guides, file sizes and three selected files" width="460">
  </picture>
</p>

<p align="center">
  <a href="https://dartpad.lumide.dev/?github=SoFluffyOS/fluffy_file_tree@main"><img src="https://dartpad.lumide.dev/assets/badges/run-on-lumide-dartpad.svg" alt="Run on Lumide DartPad" width="340" height="72"></a>
  <br>
  <sub>Try the example in your browser, over sample files. Nothing to install.</sub>
</p>

## ✨ What you get

### 🌲 Big trees, fast

- Folders list their contents the first time they open, never before.
- Rows have a fixed height and only the ones on screen are built, so 100,000 open rows scroll smoothly.
- Opening or closing a folder splices its rows in place instead of rebuilding the list.
- Memory stays bounded: the contents of big closed folders are dropped and load again when opened.

### 🔄 Live and lasting

- Open folders follow changes on disk. Bursts of changes become one reload.
- Reloads keep open folders, the selection and the focused row.
- Save `expandedIds` and pass them to `expandAll` to restore the tree next time.

### 🖱️ Mouse and keyboard

- Click, Ctrl/Cmd-click and Shift-click to select. Double-click to open.
- Right-click menus, arrow keys, Page Up and Down, and type-to-find.
- Right-to-left layouts swap Left and Right.

### 👆 Touch

- Tap to open. Long-press to start selecting several rows.
- Taller rows on phones and tablets, sized for fingers.

### 📦 Drag and drop

- Drag the selection onto a folder, and `onDrop` tells you to move it, or to copy it when Ctrl (Option on macOS) is held.
- Closed folders open when you hover over them, and the list scrolls near its edges.

### ✏️ Rename and create in place

- A name field opens right in the row, with the name, but not the extension, selected.
- Refuse a name with a reason: the field stays open and says why.

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="https://raw.githubusercontent.com/SoFluffyOS/fluffy_file_tree/main/doc/screenshots/rename-dark.webp">
    <img src="https://raw.githubusercontent.com/SoFluffyOS/fluffy_file_tree/main/doc/screenshots/rename.webp" alt="Renaming a file in its row, refused with the message Already in this folder" width="460">
  </picture>
</p>

### 🔍 Filter and sticky folders

- Filter the loaded rows by name. Matches show with the folders above them, highlighted.
- Open folders stay pinned at the top while you scroll through what's inside.

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="https://raw.githubusercontent.com/SoFluffyOS/fluffy_file_tree/main/doc/screenshots/filter-dark.webp">
    <img src="https://raw.githubusercontent.com/SoFluffyOS/fluffy_file_tree/main/doc/screenshots/filter.webp" alt="The tree filtered by st, with the matching letters highlighted" width="460">
  </picture>
</p>

### ♿ Screen readers

- Every row has a label, its selected and expanded state, and expand and collapse actions.

## 🚀 Getting started

```sh
flutter pub add fluffy_file_tree
```

Or straight from git, for example as a submodule or in `pubspec.yaml`:

```yaml
dependencies:
  fluffy_file_tree:
    git:
      url: https://github.com/SoFluffyOS/fluffy_file_tree.git
      ref: main
```

Then show a folder:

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
    onOpen: (entry) => openFile(entry.id),
    onContextMenu: (entries, position) => showMyMenu(entries, position),
    onDrop: (entries, folder, {required copy}) =>
        copy ? copyInto(entries, folder) : moveInto(entries, folder),
  );
}
```

`package:fluffy_file_tree/io.dart` uses `dart:io`, so it isn't available on the web. Everything else is. The [example](https://github.com/SoFluffyOS/fluffy_file_tree/tree/main/example) is a complete app: run it with a folder, and with `--dark` or `--light` to pick a theme. Or [run it on Lumide DartPad](https://dartpad.lumide.dev/?github=SoFluffyOS/fluffy_file_tree), right in your browser.

## 🎛️ The controller

`FileTreeController` holds the tree's state and has no widgets. The view shows it, and your code can drive it too:

```dart
await tree.ready;                         // The root has been listed.
await tree.reveal('/project/lib/a.dart'); // Open its folders and select it.
tree.filter = 'test';                     // Filter the loaded rows.
tree.showHidden = true;                   // Show dot files and hidden items.
tree.sort = (a, b) => compareNatural(b.name, a.name); // Z to A.
tree.refresh('/project/lib');             // List a folder again.

final saved = tree.expandedIds;           // Save the open folders...
await tree.expandAll(saved);              // ...and open them again later.

tree.selection;        // Selected IDs.
tree.selectedEntries;  // Selected entries, in row order.
tree.rows;             // Visible rows, top to bottom.
```

Folders come first, then files, each in natural order ("file 2" before "file 10"). A custom `sort` replaces that order.

The filter searches only folders that have been loaded. Folders you never opened aren't listed just to filter them.

The controller keeps at most `maxLoadedNodes` entries in memory (50,000 by default). Past that, it forgets the contents of the largest closed folders that hold no selection, and they load again when opened.

## 🎨 Your own look

Each row is built from a `FileTreeRowDetails`: the node, the theme, and whether the row is selected, focused, hovered, a drop target, pinned or being renamed. Pass a `rowBuilder` to use it.

Keep the default row and change parts of it:

```dart
FileTreeView(
  controller: tree,
  rowBuilder: (context, row) => FileTreeRowContent(
    row,
    icon: MyFileIcon(row.node.entry),
    nameStyle: TextStyle(color: gitColor(row.node.id)),
    trailing: GitBadge(row.node.id),
  ),
)
```

Or draw the whole row. `row.slotStart` and `row.nameStart` give the indent, and a click on the leading slot (`theme.iconSize` wide at `row.slotStart`) opens and closes the row:

```dart
rowBuilder: (context, row) => Container(
  color: row.isSelected ? Colors.blue.shade100 : null,
  padding: EdgeInsetsDirectional.only(start: row.slotStart),
  child: Row(children: [
    Icon(row.node.isFolder ? Icons.folder : Icons.description, size: 16),
    const SizedBox(width: 6),
    Text(row.node.name),
  ]),
)
```

The view wraps every row in the same input handling, drag and drop and semantics, so a custom row needs no gesture code. For a view entirely your own, use the controller: `rows`, `expand`, `select`, `startRename` and the rest work without `FileTreeView`.

### Theme

Wrap the tree in a `FileTreeTheme`. `FileTreeThemeData.of(context)` is the default for the context: light or dark, taller rows on touch screens, and the ambient text style. Change what you need with `copyWith`:

```dart
FileTreeTheme(
  data: FileTreeThemeData.of(context).copyWith(
    rowHeight: 28,
    indent: 12,
    leading: FileTreeLeading.chevron,
    folderColor: Color(0xFF8B5CF6),
    stickyFolders: 3,
  ),
  child: FileTreeView(controller: tree),
)
```

`leading` sets what each row starts with:

| `leading` | Folders | Files |
| --- | --- | --- |
| `icon` (default) | Folder icon | File icon |
| `chevron` | Chevron | File icon |
| `chevronAndIcon` | Chevron and folder icon | Empty slot and file icon |

The first two use one slot, so every name lines up.

## ✏️ Renaming and creating

The tree shows a name field in the row and tells you what was typed. It renames and creates nothing itself:

```dart
final name = await tree.startRename(
  entry.id,
  check: (name) => siblings.contains(name) ? 'Already in this folder' : null,
);
if (name != null) {
  await File(entry.id).rename(p.join(p.dirname(entry.id), name));
}

final folderName = await tree.startCreate(folderId, isFolder: true);
if (folderName != null) {
  await Directory(p.join(folderId, folderName)).create();
}
```

- `startCreate` opens the folder and adds an empty row in it.
- Enter commits, Escape cancels, and clicking away commits a usable name.
- A name that `check` refuses shows its reason and keeps the field open.
- An empty or unchanged name gives `null`.
- Once the files change, the source's watch shows the result, or call `tree.refresh(folderId)`.

Bind these to your own keys and menus, for example F2 with `CallbackShortcuts` around the view. Keys the tree doesn't use pass up to its ancestors.

## 🗂️ Your own source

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

- **Errors.** Throw from `list`, and the folder's row says "Couldn't open". Opening it again tries again.
- **Nested files.** To nest files under a file, such as generated files under their source, give it `isExpandable: true`. The tree lists it like a folder, and `list` returns the nested files for its ID.
- **Several roots.** For the folders of a workspace, use a hidden root whose `list` returns them.
- **Tests and demos.** `MemoryTreeSource` builds a tree from nested maps.

## ⌨️ Keys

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

With a mouse, a double-click opens a file or opens or closes a folder. Set `openOnSingleClick` to open files with one click. Clicking a chevron only opens or closes its folder.

With touch, a tap opens a file or opens or closes a folder. A long press starts selecting: taps then add or remove rows until nothing is selected.

## ⚡ Performance

Measured with `flutter test benchmark/tree_benchmark.dart` on an AMD Ryzen 9 7945HX. `flutter test` runs unoptimized code, so release builds are faster.

| Task | Time |
| --- | --- |
| List and sort a folder of 50,000 entries | 59 ms |
| Open 100 folders into 100,100 rows | 93 ms |
| Close and reopen a folder in 100,100 rows | 0.5 ms |
| Filter 100,100 rows | 15 ms |
| Select all 100,100 rows | 13 ms |
| A frame while jumping through 100,100 rows | 11 ms |

## 💻 Platforms

| Platform | The tree | `LocalTreeSource` |
| --- | --- | --- |
| 🤖 **Android** | ✅ Touch-sized rows | ✅ Folders your app can read |
| 🍎 **iOS** | ✅ Touch-sized rows | ✅ Your app's own folders |
| 🍏 **macOS** | ✅ | ✅ Outside your app's container, with the matching sandbox entitlements |
| 🪟 **Windows** | ✅ | ✅ Also hides items with the Hidden attribute |
| 🐧 **Linux** | ✅ | ✅ |
| 🌐 **Web** | ✅ | ❌ No `dart:io`: bring your own source |

## 🤝 Contributing

Bug reports and pull requests are welcome.

- 🐛 **A bug?** Open an issue with what you did, what you expected and what happened. A small source or tree that shows it helps a lot.
- 💻 **Code?** Run `dart format .`, `dart analyze` and `flutter test` before you open a pull request. Commit messages follow [Conventional Commits](https://www.conventionalcommits.org).

## ❤️ Sponsor

fluffy_file_tree is free and always will be. If it saves you time, you can [sponsor me on GitHub](https://github.com/sponsors/simonpham) ❤️

## 📜 License

[MIT](https://github.com/SoFluffyOS/fluffy_file_tree/blob/main/LICENSE).

## Happy Coding 🦊
