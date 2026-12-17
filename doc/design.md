# fluffy_file_tree design

Status: accepted, 17 December 2026.

A file and folder tree for Flutter that stays fast with hundreds of
thousands of rows, loads folders only when they open, and works the same
with a mouse, a keyboard, touch and a screen reader. It depends on nothing
but Flutter's widgets library, so any app can use it with its own look.

## Goals

- **Fast at any size.** Scrolling, expanding and selecting cost the same
  in a tree of 100 rows and one of 500,000. Nothing walks the whole tree on
  a frame.
- **Lazy and asynchronous.** Children come from a source when a folder
  first opens. Slow folders show a loading row; failed folders say why.
- **Live.** A source can report changes. Bursts are batched; reloads never
  pile up; open folders and the selection survive a reload.
- **Complete interaction model.** Keyboard navigation in the style desktop
  file managers use, multi-select, type-to-find, drag and drop with
  auto-expand and edge scroll, touch, context menus.
- **Accessible.** Each row reports its name, kind, level, position,
  expanded and selected state.
- **Yours to style.** A theme with sensible defaults, painted icons that
  need no font, and builders for the parts an app wants to own.
- **Web-safe core.** `package:fluffy_file_tree/fluffy_file_tree.dart` never
  imports `dart:io`. A local disk source lives in
  `package:fluffy_file_tree/io.dart`.

## Non-goals for 0.1

- Editing names inline and creating items: the app does this, through
  callbacks and its own field (a row builder can host one).
- Animated expansion. Instant expansion keeps large trees cheap; an
  animation can come later behind an option.
- Columns (a tree table). Rows show a name and an optional trailing widget.

## What other trees get wrong

Read on 17 December 2026: flutter_fancy_tree_view (discontinued), the
framework's TreeSliver and two_dimensional_scrollables' TreeView,
animated_tree_view, flutter_simple_treeview, flutter_treeview,
flutter_directory_tree, fluent_ui's TreeView, and VS Code's explorer
requests.

| Problem seen elsewhere | Evidence | This package |
|---|---|---|
| The whole tree must exist up front; no lazy children | flutter/flutter#148358 | Folders load from the source when they open |
| Every toggle re-flattens the tree and finds rows with `indexOf` | TreeSliver source | Toggles splice one span; nodes know their row |
| Animation rebuilds every row each frame, clips wrong when scrolled; per-row animations jank at 5,000 rows | flutter/flutter#197726, #197725; animated_tree_view#53 | No row animation in 0.1; only the chevron turns |
| State kept in nodes or widgets is lost on reorder or tab switch | fancy_tree_view#62, animated_tree_view#34 | Expansion, selection and focus live in the controller and survive reloads; `expandedIds` saves them |
| One focus node per row breaks focus | fluent_ui#834 | One focus node for the tree, with a focused row |
| No keyboard, selection or tree semantics | flutter/flutter#148357, #161690 | Full keyboard model, multi-select, row semantics with expand and collapse actions |
| Nested `Column`s build every node | google/flutter.widgets#204 | Fixed-extent lazy list |
| Crashes when the last folder collapses, on double-click, with zero durations | flutter/flutter#149182, #170757, #153889 | Tested explicitly |
| Single click only | VS Code#9388 | Single or double click, an option |
| Filtering misses unloaded folders | VS Code#66971 | 0.1 says plainly that the filter covers loaded folders; a source search can come later |
| A forced move to Material broke users | fancy_tree_view2 2.0 | Only `flutter/widgets.dart` |

Requests left for later: horizontal scroll (fancy_tree_view#53, VS Code#15539),
compact folders (VS Code#41627), reordering drops before and after rows
(animated_tree_view#19). File trees sort themselves, so 0.1 drops only into
folders.

## Model

```
FileTreeSource          where entries come from (app-provided or LocalTreeSource)
  └ FileTreeController  loaded nodes, expansion, selection, focus, filter
      └ visible rows    a flat list rebuilt only where it changed
          └ FileTreeView  draws the rows on screen and handles input
```

### Entries and sources

```dart
class FileTreeEntry {
  final String id;          // unique within the source; a path for local files
  final String name;
  final bool isFolder;
  final bool isHidden;
  final int? size;
  final DateTime? modified;
  final Object? data;       // anything the app wants to carry
}

abstract class FileTreeSource {
  Future<List<FileTreeEntry>> list(String folderId);
  Stream<FileTreeChange>? watch(String folderId) => null;  // optional
}
```

IDs are opaque strings, so a source can be a disk, an archive, a remote
host or an in-memory model.

### Nodes

The controller keeps one node per loaded entry: its entry, parent,
children (null until loaded), expanded and loading flags, an error and a
stale flag. Each folder keeps **all** of its children and, separately,
the children that pass the current visibility rules (hidden items,
filter). Changing those rules reapplies them to loaded folders without
reading the source again.

A reload matches new entries to existing nodes by ID, so open folders,
their children and the selection survive it.

### Visible rows

The view draws a flat list of rows, each a node with its depth. Every
node knows its row index, so finding a row costs nothing.

- Expanding a folder splices its visible subtree into the list: cost is
  the size of that subtree, not the tree.
- Collapsing removes the folder's span, found by depth.
- Changes to visibility rules rebuild the list once.
- After a splice, the row numbers below it are rewritten: a pass of plain
  integer writes, far cheaper than rebuilding a map.

### Loading and changes

- A folder loads the first time it opens, or when it opens again after it
  went stale.
- `refresh(id)` reloads one folder. A refresh asked for while one runs for
  the same folder makes exactly one more run after it.
- Watched changes are batched: the controller waits for a quiet moment
  (default 250 ms), but reloads at least once a second while changes keep
  coming. Past a burst size it reloads every open folder once instead of
  each changed one. Loaded but collapsed folders are only marked stale and
  reload when they next open.
- A delete followed shortly by a create of the same ID (how many editors
  save on Windows) is not shown as a removal.
- Results that arrive after their folder was removed or reloaded again are
  dropped.

### Memory

The controller keeps at most `maxLoadedNodes` (default 50,000) nodes. Past
that it drops the loaded children of the largest collapsed folders first.
They load again when opened.

## View

### Rendering

- Fixed row height from the theme. The list is a `ListView.builder` with
  `itemExtent`, so only rows on screen are built, scrolling and the
  scrollbar are Flutter's own, and `ScrollController` works as usual.
- Rows are keyed by node ID and wrapped in `RepaintBoundary`.
- Indent guides are painted by one painter per row, a line at each level
  inside open folders, with no extra widgets.
- **Sticky folders**: while scrolling inside open folders, their rows stay
  pinned at the top, outermost first, up to a limit, and the last one is
  pushed up as its contents end. Computed from the visible rows near the
  top, so the cost does not grow with the tree. Selecting a pinned folder
  scrolls to it.

### Input

| Input | Action |
|---|---|
| Up / Down | Move focus |
| Right | Open the folder, or move to its first child |
| Left | Close the folder, or move to its parent |
| Home / End, Page Up / Page Down | Jump |
| Enter | Open (`onOpen`) |
| Space | Toggle selection of the focused row |
| Shift + move or click | Extend the selection from the anchor |
| Ctrl/Cmd + click, Ctrl/Cmd + Space | Add or remove one row |
| Ctrl/Cmd + A | Select all visible rows |
| `*` | Open every loaded folder under the focused one |
| Typing | Jump to the next row whose name starts with the typed text |
| Escape | Clear the selection, then the filter |

- Mouse: click selects; double-click opens (or single-click, an option);
  clicking the chevron only toggles. Right-click reports the rows and the
  position to `onContextMenu`.
- Touch: tap opens a folder or the file; long-press starts selection
  mode, in which taps toggle.
- Drag and drop: a mouse drag starts past a small distance, so clicks never
  turn into drags. Folders accept drops (`onDrop` decides move or copy);
  hovering a closed folder opens it after a delay; hovering near an edge
  scrolls.

### Accessibility

Each row has a label (`name, folder, level 2, 3 of 12`), selected and
expanded state, and tap and long-press actions. Focus follows the
keyboard focus.

### Theme

`FileTreeTheme` (an inherited widget) with `FileTreeThemeData`: row
height, indent, padding, text styles, colors for text, icons, hover,
selection, focus ring and guides, and an icon builder. The defaults read
the ambient `DefaultTextStyle` and work on light and dark backgrounds.
`rowBuilder` replaces a row's content, `trailingBuilder` adds to it.

## Public API sketch

```dart
final controller = FileTreeController(
  source: LocalTreeSource(root: '/home/me/project'),
  rootId: '/home/me/project',
);

FileTreeView(
  controller: controller,
  onOpen: (entry) => openFile(entry.id),
  onContextMenu: (entries, position) => showMenu(...),
  onDrop: (entries, folder, copy) => move(entries, folder),
)
```

## Testing

- Controller unit tests: loading, splicing, reload matching, stale
  folders, burst batching, dropped late results, memory limit, filter.
- Widget tests: keyboard model, selection, type-to-find, sticky folders,
  drag and drop, touch, semantics.
- Benchmarks as tests with budgets: flatten and expand at 100k rows,
  filter over 200k loaded nodes.
- `dart pub publish --dry-run` and `pana` before each release.

## Package layout

```
lib/
  fluffy_file_tree.dart        public, web-safe
  io.dart                      LocalTreeSource (dart:io)
  src/
    entry.dart  source.dart  controller.dart  rows.dart  sticky.dart
    view.dart  row.dart  theme.dart  icons.dart  keys.dart  drag.dart
example/                       desktop + web example
test/
```
