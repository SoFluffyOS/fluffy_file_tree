## 1.0.0+1

- The README's screenshots and links show on pub.dev.

## 1.0.0

- First release: a lazy, virtualized file tree with keyboard, mouse, touch
  and screen reader support, multi-select, type-to-find, drag and drop,
  sticky folders, live changes and a local disk source.
- Rows are built from `FileTreeRowDetails`: keep `FileTreeRowContent` with
  your own icon, name style and badge, or draw rows yourself.
- Rename and create in place with `startRename` and `startCreate`, which
  complete with the name typed.
- Files can hold nested files (`FileTreeEntry.isExpandable`).
