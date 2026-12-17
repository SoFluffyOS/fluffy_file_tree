import 'package:fluffy_file_tree/fluffy_file_tree.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'source.dart';

/// Run with a folder to show it. `--dark` or `--light` overrides the
/// system's brightness.
void main(List<String> args) {
  final brightness = switch (args) {
    _ when args.contains('--dark') => Brightness.dark,
    _ when args.contains('--light') => Brightness.light,
    _ => null,
  };
  final (source, rootId) = openSource([
    for (final arg in args)
      if (!arg.startsWith('--')) arg,
  ]);
  runApp(ExampleApp(source: source, rootId: rootId, brightness: brightness));
}

/// The example's colors, in light or dark.
class Palette {
  const Palette.light()
    : ink = const Color(0xff1f2328),
      paper = const Color(0xfff6f8fa),
      field = const Color(0xffffffff),
      line = const Color(0xffd0d7de),
      muted = const Color(0xff656d76),
      hint = const Color(0xff8c959f),
      link = const Color(0xff0969da);

  const Palette.dark()
    : ink = const Color(0xffe6edf3),
      paper = const Color(0xff161b22),
      field = const Color(0xff0d1117),
      line = const Color(0xff30363d),
      muted = const Color(0xff8d96a0),
      hint = const Color(0xff6e7681),
      link = const Color(0xff4493f8);

  final Color ink;
  final Color paper;
  final Color field;
  final Color line;
  final Color muted;
  final Color hint;
  final Color link;
}

/// A file tree with a filter field, a hidden-items switch and a status line.
class ExampleApp extends StatefulWidget {
  /// Creates the app over [source], starting at [rootId].
  const ExampleApp({
    super.key,
    required this.source,
    required this.rootId,
    this.brightness,
  });

  /// The brightness to show whatever the system uses, or null to follow it.
  final Brightness? brightness;

  /// Where the entries come from.
  final FileTreeSource source;

  /// The folder at the top of the tree.
  final String rootId;

  @override
  State<ExampleApp> createState() => _ExampleAppState();
}

class _ExampleAppState extends State<ExampleApp> {
  late final tree = FileTreeController(
    source: widget.source,
    rootId: widget.rootId,
  );
  final filter = TextEditingController();
  final filterFocus = FocusNode();
  String status = '';

  @override
  void initState() {
    super.initState();
    filter.addListener(() => tree.filter = filter.text);
    tree.addListener(_describe);
  }

  @override
  void dispose() {
    tree.dispose();
    filter.dispose();
    filterFocus.dispose();
    super.dispose();
  }

  void _describe() {
    final selected = tree.selectedEntries;
    final next = switch (selected.length) {
      0 => '${tree.rows.length} rows',
      1 => selected.single.id,
      _ => '${selected.length} selected',
    };
    if (next != status) setState(() => status = next);
  }

  void _say(String message) => setState(() => status = message);

  /// The folder new entries go in: the focused folder, or the focused
  /// file's folder, or the root.
  String get _targetFolder => switch (tree.focusedNode) {
    final node? when node.isFolder => node.id,
    final node? => node.parent?.id ?? widget.rootId,
    null => widget.rootId,
  };

  /// Refuses a name another entry in [folder] already has.
  FileTreeNameCheck _freeIn(FileTreeNode? folder, {String? current}) => (name) {
    final taken = (folder?.children ?? const <FileTreeNode>[]).any(
      (child) => child.name == name && child.name != current,
    );
    return taken ? 'Already in this folder' : null;
  };

  Future<void> _create({required bool isFolder}) async {
    final folderId = _targetFolder;
    final name = await tree.startCreate(
      folderId,
      isFolder: isFolder,
      check: _freeIn(tree.nodeOf(folderId)),
    );
    if (name != null) {
      _say(
        'New ${isFolder ? 'folder' : 'file'} "$name" (the example changes nothing)',
      );
    }
  }

  Future<void> _rename() async {
    final node = tree.focusedNode;
    if (node == null) {
      return;
    }
    final name = await tree.startRename(
      node.id,
      check: _freeIn(node.parent, current: node.name),
    );
    if (name != null) {
      _say('Rename ${node.name} to "$name" (the example changes nothing)');
    }
  }

  /// The default row, with each file's size at its end.
  Widget _row(BuildContext context, FileTreeRowDetails details) {
    final size = details.node.entry.size;
    return FileTreeRowContent(
      details,
      trailing: size == null || details.node.isFolder
          ? null
          : Text(
              _formatSize(size),
              style: TextStyle(fontSize: 11, color: details.theme.muted),
            ),
    );
  }

  static String _formatSize(int bytes) => switch (bytes) {
    < 1024 => '$bytes B',
    < 1024 * 1024 => '${(bytes / 1024).toStringAsFixed(1)} KB',
    _ => '${(bytes / 1024 / 1024).toStringAsFixed(1)} MB',
  };

  @override
  Widget build(BuildContext context) {
    return WidgetsApp(
      color: const Color(0xff0969da),
      debugShowCheckedModeBanner: false,
      title: 'fluffy_file_tree',
      pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
        settings: settings,
        pageBuilder: (context, _, _) => builder(context),
      ),
      builder: (context, child) {
        final media = MediaQuery.of(context);
        final brightness = widget.brightness;
        if (brightness == null) {
          return child ?? const SizedBox.shrink();
        }
        return MediaQuery(
          data: media.copyWith(platformBrightness: brightness),
          child: child ?? const SizedBox.shrink(),
        );
      },
      home: Builder(builder: _home),
    );
  }

  Widget _home(BuildContext context) {
    final colors = switch (MediaQuery.platformBrightnessOf(context)) {
      Brightness.dark => const Palette.dark(),
      Brightness.light => const Palette.light(),
    };
    final text = TextStyle(
      fontSize: 13,
      color: colors.ink,
      fontFamily: 'Segoe UI',
    );
    return DefaultTextStyle(
      style: text,
      child: ColoredBox(
        color: colors.paper,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _toolbar(text, colors),
            SizedBox(height: 1, child: ColoredBox(color: colors.line)),
            Expanded(
              child: FileTreeTheme(
                data: FileTreeThemeData.of(
                  context,
                ).copyWith(background: colors.paper),
                child: CallbackShortcuts(
                  bindings: {
                    const SingleActivator(LogicalKeyboardKey.f2): _rename,
                  },
                  child: FileTreeView(
                    controller: tree,
                    autofocus: true,
                    rowBuilder: _row,
                    onOpen: (entry) => _say('Open ${entry.name}'),
                    onContextMenu: (entries, _) => _say(
                      'Menu for ${entries.map((e) => e.name).join(', ')}',
                    ),
                    onDrop: (entries, folder, {required copy}) => _say(
                      '${copy ? 'Copy' : 'Move'} ${entries.length} '
                      'into ${folder.name}',
                    ),
                    emptyBuilder: (_) =>
                        const Center(child: Text('This folder is empty')),
                  ),
                ),
              ),
            ),
            SizedBox(height: 1, child: ColoredBox(color: colors.line)),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              child: Text(
                status,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: text.copyWith(color: colors.muted),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _link(
    String label,
    VoidCallback onTap,
    TextStyle text,
    Palette colors,
  ) => GestureDetector(
    onTap: onTap,
    child: Text(label, style: text.copyWith(color: colors.link)),
  );

  Widget _toolbar(TextStyle text, Palette colors) => Padding(
    padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
    child: Row(
      children: [
        Expanded(
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: colors.field,
              border: Border.all(color: colors.line),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
              child: Stack(
                children: [
                  ListenableBuilder(
                    listenable: filter,
                    builder: (context, _) => filter.text.isEmpty
                        ? Text(
                            'Filter open folders',
                            style: text.copyWith(color: colors.hint),
                          )
                        : const SizedBox.shrink(),
                  ),
                  EditableText(
                    controller: filter,
                    focusNode: filterFocus,
                    style: text,
                    cursorColor: colors.ink,
                    backgroundCursorColor: colors.line,
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        _link('New file', () => _create(isFolder: false), text, colors),
        const SizedBox(width: 12),
        _link('New folder', () => _create(isFolder: true), text, colors),
        const SizedBox(width: 12),
        GestureDetector(
          onTap: () => setState(() => tree.showHidden = !tree.showHidden),
          child: Text(
            tree.showHidden ? 'Hide hidden' : 'Show hidden',
            style: text.copyWith(color: colors.link),
          ),
        ),
        const SizedBox(width: 12),
        GestureDetector(
          onTap: tree.collapseAll,
          child: Text('Collapse all', style: text.copyWith(color: colors.link)),
        ),
      ],
    ),
  );
}
