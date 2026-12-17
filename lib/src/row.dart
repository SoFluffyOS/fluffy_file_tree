import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import 'controller.dart';
import 'icons.dart';
import 'theme.dart';

/// Where a row's chevron sits, measured from the row's start edge.
double chevronStart(FileTreeThemeData theme, int depth) =>
    theme.padding.left + depth * theme.indent;

/// How a [FileTreeView] draws one row: background, indent guides, chevron,
/// icon, name and an optional [trailing] widget.
///
/// Use it from a `rowBuilder` to wrap or extend the default row.
class FileTreeRowContent extends StatelessWidget {
  /// Creates the content of [node]'s row.
  const FileTreeRowContent({
    super.key,
    required this.node,
    required this.theme,
    required this.height,
    this.selected = false,
    this.focused = false,
    this.treeFocused = false,
    this.hovered = false,
    this.dropping = false,
    this.joinAbove = false,
    this.joinBelow = false,
    this.filter = '',
    this.trailing,
  });

  /// The row's node.
  final FileTreeNode node;

  /// The tree's theme, completed with defaults.
  final FileTreeThemeData theme;

  /// The row's height.
  final double height;

  /// Whether the row is selected.
  final bool selected;

  /// Whether the row has the keyboard focus.
  final bool focused;

  /// Whether the tree has the keyboard focus.
  final bool treeFocused;

  /// Whether the pointer is over the row.
  final bool hovered;

  /// Whether dragged items would drop into this folder.
  final bool dropping;

  /// Whether the row above shares this row's background, so the corners
  /// between them stay square.
  final bool joinAbove;

  /// Whether the row below shares this row's background.
  final bool joinBelow;

  /// The filter text in lower case, to highlight in the name.
  final String filter;

  /// A widget at the end of the row.
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final background = dropping
        ? theme.dropTarget
        : selected
        ? (treeFocused ? theme.selection : theme.selectionInactive)
        : hovered
        ? theme.hover
        : null;
    final hidden = node.entry.isHidden;
    final ink = hidden ? theme.muted! : theme.foreground!;
    final open = node.isExpanded && node.isFolder;
    final icon =
        theme.iconBuilder?.call(context, node, open) ??
        (node.isFolder
            ? FolderIcon(
                color: hidden
                    ? theme.folderColor!.withValues(alpha: .55)
                    : theme.folderColor!,
                open: open,
                size: theme.iconSize,
              )
            : FileIcon(color: theme.fileColor!, size: theme.iconSize));
    final start = chevronStart(theme, node.depth);

    final Widget chevron = switch (node) {
      FileTreeNode(isLoading: true) => _Spinner(
        color: theme.muted!,
        size: theme.iconSize,
      ),
      FileTreeNode(isFolder: true) => Transform.flip(
        flipX: rtl,
        child: ChevronIcon(
          color: theme.muted!,
          open: open,
          size: theme.iconSize,
        ),
      ),
      _ => SizedBox.square(dimension: theme.iconSize),
    };
    final leading = switch (theme.leading) {
      FileTreeLeading.chevronAndIcon => [
        chevron,
        SizedBox(width: theme.gap / 2),
        icon,
      ],
      FileTreeLeading.chevron when node.isFolder => [chevron],
      FileTreeLeading.icon when node.isLoading => [chevron],
      _ => [icon],
    };

    return CustomPaint(
      painter: theme.showGuides && node.depth > 0
          ? _GuidePainter(depth: node.depth, theme: theme, rtl: rtl)
          : null,
      child: DecoratedBox(
        decoration: _Highlight(
          color: background,
          radius: theme.radius.copyWith(
            topLeft: joinAbove && background != null ? Radius.zero : null,
            topRight: joinAbove && background != null ? Radius.zero : null,
            bottomLeft: joinBelow && background != null ? Radius.zero : null,
            bottomRight: joinBelow && background != null ? Radius.zero : null,
          ),
          focus: focused && treeFocused ? theme.focus : null,
          fullRadius: theme.radius,
          inset: theme.highlightInset,
        ),
        child: SizedBox(
          height: height,
          child: Row(
            children: [
              SizedBox(width: start),
              ...leading,
              SizedBox(width: theme.gap),
              Expanded(child: _name(ink)),
              if (node.error != null)
                Padding(
                  padding: const EdgeInsetsDirectional.only(start: 6),
                  child: Text(
                    "Couldn't open",
                    style: theme.textStyle!.copyWith(color: theme.muted),
                  ),
                ),
              ?trailing,
              SizedBox(width: theme.padding.right),
            ],
          ),
        ),
      ),
    );
  }

  Widget _name(Color ink) {
    final style = theme.textStyle!.copyWith(color: ink);
    final name = node.name;
    final at = filter.isEmpty ? -1 : name.toLowerCase().indexOf(filter);
    if (at < 0) {
      return Text(
        name,
        style: style,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        softWrap: false,
      );
    }
    return Text.rich(
      TextSpan(
        style: style,
        children: [
          TextSpan(text: name.substring(0, at)),
          TextSpan(
            text: name.substring(at, at + filter.length),
            style: theme.matchStyle,
          ),
          TextSpan(text: name.substring(at + filter.length)),
        ],
      ),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      softWrap: false,
    );
  }
}

class _GuidePainter extends CustomPainter {
  const _GuidePainter({
    required this.depth,
    required this.theme,
    required this.rtl,
  });

  final int depth;
  final FileTreeThemeData theme;
  final bool rtl;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = theme.guide!
      ..strokeWidth = 1;
    for (var level = 0; level < depth; level++) {
      final fromStart = chevronStart(theme, level) + theme.iconSize / 2 + .5;
      final x = rtl ? size.width - fromStart : fromStart;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
  }

  @override
  bool shouldRepaint(_GuidePainter old) =>
      old.depth != depth || old.theme != theme || old.rtl != rtl;
}

class _Spinner extends StatefulWidget {
  const _Spinner({required this.color, required this.size});

  final Color color;
  final double size;

  @override
  State<_Spinner> createState() => _SpinnerState();
}

class _SpinnerState extends State<_Spinner>
    with SingleTickerProviderStateMixin {
  late final _turn = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat();

  @override
  void dispose() {
    _turn.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RotationTransition(
    turns: _turn,
    child: CustomPaint(
      size: Size.square(widget.size),
      painter: _ArcPainter(widget.color),
    ),
  );
}

class _ArcPainter extends CustomPainter {
  const _ArcPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final inset = size.width * .22;
    canvas.drawArc(
      Rect.fromLTWH(
        inset,
        inset,
        size.width - inset * 2,
        size.height - inset * 2,
      ),
      0,
      math.pi * 1.4,
      false,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = size.width / 10
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_ArcPainter old) => old.color != color;
}

/// A row's background and focus outline, inset from the row's sides.
class _Highlight extends Decoration {
  const _Highlight({
    required this.color,
    required this.radius,
    required this.focus,
    required this.fullRadius,
    required this.inset,
  });

  final Color? color;
  final BorderRadius radius;
  final Color? focus;
  final BorderRadius fullRadius;
  final double inset;

  @override
  BoxPainter createBoxPainter([VoidCallback? onChanged]) =>
      _HighlightPainter(this);

  @override
  bool operator ==(Object other) =>
      other is _Highlight &&
      other.color == color &&
      other.radius == radius &&
      other.focus == focus &&
      other.fullRadius == fullRadius &&
      other.inset == inset;

  @override
  int get hashCode => Object.hash(color, radius, focus, fullRadius, inset);
}

class _HighlightPainter extends BoxPainter {
  _HighlightPainter(this.decoration);

  final _Highlight decoration;

  @override
  void paint(Canvas canvas, Offset offset, ImageConfiguration configuration) {
    final size = configuration.size;
    if (size == null) return;
    final d = decoration;
    final rect = Rect.fromLTWH(
      offset.dx + d.inset,
      offset.dy,
      size.width - d.inset * 2,
      size.height,
    );
    if (d.color case final color?) {
      canvas.drawRRect(d.radius.toRRect(rect), Paint()..color = color);
    }
    if (d.focus case final focus?) {
      canvas.drawRRect(
        d.fullRadius.toRRect(rect.deflate(.5)),
        Paint()
          ..color = focus
          ..style = PaintingStyle.stroke,
      );
    }
  }
}
