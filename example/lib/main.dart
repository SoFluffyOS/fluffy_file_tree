import 'package:fluffy_file_tree/fluffy_file_tree.dart';
import 'package:flutter/widgets.dart';

import 'source.dart';

void main(List<String> args) {
  final (source, rootId) = openSource(args);
  runApp(ExampleApp(source: source, rootId: rootId));
}

/// A file tree with a filter field, a hidden-items switch and a status line.
class ExampleApp extends StatefulWidget {
  /// Creates the app over [source], starting at [rootId].
  const ExampleApp({super.key, required this.source, required this.rootId});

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

  static const ink = Color(0xff1f2328);
  static const paper = Color(0xfff6f8fa);
  static const line = Color(0xffd0d7de);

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

  @override
  Widget build(BuildContext context) {
    const text = TextStyle(fontSize: 13, color: ink, fontFamily: 'Segoe UI');
    return WidgetsApp(
      color: ink,
      debugShowCheckedModeBanner: false,
      title: 'fluffy_file_tree',
      pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
        settings: settings,
        pageBuilder: (context, _, _) => builder(context),
      ),
      home: DefaultTextStyle(
        style: text,
        child: ColoredBox(
          color: paper,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _toolbar(text),
              const SizedBox(height: 1, child: ColoredBox(color: line)),
              Expanded(
                child: FileTreeTheme(
                  data: const FileTreeThemeData(background: paper),
                  child: FileTreeView(
                    controller: tree,
                    autofocus: true,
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
              const SizedBox(height: 1, child: ColoredBox(color: line)),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                child: Text(
                  status,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: text.copyWith(color: const Color(0xff656d76)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _toolbar(TextStyle text) => Padding(
    padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
    child: Row(
      children: [
        Expanded(
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: const Color(0xffffffff),
              border: Border.all(color: line),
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
                            style: text.copyWith(
                              color: const Color(0xff8c959f),
                            ),
                          )
                        : const SizedBox.shrink(),
                  ),
                  EditableText(
                    controller: filter,
                    focusNode: filterFocus,
                    style: text,
                    cursorColor: ink,
                    backgroundCursorColor: line,
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        GestureDetector(
          onTap: () => setState(() => tree.showHidden = !tree.showHidden),
          child: Text(
            tree.showHidden ? 'Hide hidden' : 'Show hidden',
            style: text.copyWith(color: const Color(0xff0969da)),
          ),
        ),
        const SizedBox(width: 12),
        GestureDetector(
          onTap: tree.collapseAll,
          child: Text(
            'Collapse all',
            style: text.copyWith(color: const Color(0xff0969da)),
          ),
        ),
      ],
    ),
  );
}
