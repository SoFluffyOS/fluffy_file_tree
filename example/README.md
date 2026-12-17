# fluffy_file_tree example

A file tree over this computer's folders, or over sample data on the web.

```sh
flutter run -d windows   # or macos, linux, chrome
flutter run -d windows -a C:\some\folder
flutter run -d windows -a C:\some\folder -a --dark   # or --light
```

With no folder given it opens the current folder. It follows the system's
light or dark mode unless you pass `--dark` or `--light`. Press F2 to rename
the focused row; New file and New folder add a row to name. The example
only reports the names: it changes no files.
