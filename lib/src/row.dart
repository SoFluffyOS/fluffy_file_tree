import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import 'controller.dart';
import 'icons.dart';
import 'name_field.dart';
import 'theme.dart';

/// Everything about one row that a row builder needs to draw it.
///
/// [FileTreeView] makes one per visible row and passes it to its
/// `rowBuilder`; [FileTreeRowContent] draws the default row from it.
@immutable
class FileTreeRowDetails {
  /// Describes [node]'s row.
  const FileTreeRowDetails({
    required this.node,
    required this.controller,
    required this.theme,
    required this.height,
    this.isSelected = false,
    this.isFocused = false,
    this.isTreeFocused = false,
    this.isHovered = false,
    this.isDropTarget = false,
    this.joinsAbove = false,
    this.joinsBelow = false,
    this.isPinned = false,
  });

  /// The row's node.
  final FileTreeNode node;

  /// The tree the row belongs to.
  final FileTreeController controller;

  /// The tree's theme.
  final FileTreeThemeData theme;

  /// The row's height, with text scaling.
  final double height;

  /// Whether the row is selected.
  final bool isSelected;

  /// Whether the row has the keyboard focus within the tree.
  final bool isFocused;

  /// Whether the tree has the keyboard focus.
  final bool isTreeFocused;

  /// Whether the pointer is over the row.
  final bool isHovered;

  /// Whether the items being dragged would drop into this folder.
  final bool isDropTarget;

  /// Whether the row above is selected too, so their backgrounds join.
  final bool joinsAbove;

  /// Whether the row below is selected too, so their backgrounds join.
  final bool joinsBelow;

  /// Whether this is a copy of a folder pinned at the top while its
  /// contents scroll.
  final bool isPinned;

  /// Whether the row shows a name field: see [FileTreeController.edit].
  bool get isEditing => controller.edit?.node == node;

  /// The filter text in lower case, to highlight in names.
  String get filter => controller.filter;

  /// Where the row's leading slot starts, from its start edge.
  double get slotStart => theme.slotStart(node.depth);

  /// Where the row's name starts, from its start edge.
  double get nameStart => slotStart + theme.slotWidth + theme.gap;

  @override
  bool operator ==(Object other) =>
      other is FileTreeRowDetails &&
      other.node == node &&
      other.controller == controller &&
      other.theme == theme &&
      other.height == height &&
      other.isSelected == isSelected &&
      other.isFocused == isFocused &&
      other.isTreeFocused == isTreeFocused &&
      other.isHovered == isHovered &&
      other.isDropTarget == isDropTarget &&
      other.joinsAbove == joinsAbove &&
      other.joinsBelow == joinsBelow &&
      other.isPinned == isPinned;

  @override
  int get hashCode => Object.hash(
    node,
    controller,
    theme,
    height,
    isSelected,
    isFocused,
    isTreeFocused,
    isHovered,
    isDropTarget,
    joinsAbove,
    joinsBelow,
    isPinned,
  );
}

/// The default row: background, indent guides, the leading slot, the name
/// (or a name field while editing) and an optional [trailing] widget.
///
/// Return it from a `rowBuilder` with your own [icon], [nameStyle] or
/// [trailing], such as a file type icon or a version control badge.
class FileTreeRowContent extends StatelessWidget {
  /// Draws the row [details] describes.
  const FileTreeRowContent(
    this.details, {
    super.key,
    this.icon,
    this.nameStyle,
    this.trailing,
  });

  /// The row to draw.
  final FileTreeRowDetails details;

  /// Replaces the default folder or file icon.
  final Widget? icon;

  /// Merged into the theme's text style for the name.
  final TextStyle? nameStyle;

  /// A widget at the end of the row.
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final node = details.node;
    final theme = details.theme;

    return CustomPaint(
      painter: switch (theme.showGuides && node.depth > 0) {
        true => _GuidePainter(depth: node.depth, theme: theme, rtl: rtl),
        false => null,
      },
      child: DecoratedBox(
        decoration: _highlight(),
        child: SizedBox(
          height: details.height,
          child: Row(
            children: [
              SizedBox(width: details.slotStart),
              ..._leading(rtl),
              SizedBox(width: theme.gap),
              Expanded(child: _name()),
              if (node.error != null)
                Padding(
                  padding: const EdgeInsetsDirectional.only(start: 6),
                  child: Text(
                    "Couldn't open",
                    style: theme.textStyle.copyWith(color: theme.error),
                  ),
                ),
              ?trailing,
              SizedBox(width: theme.padding),
            ],
          ),
        ),
      ),
    );
  }

  _Highlight _highlight() {
    final theme = details.theme;
    final background = switch (details) {
      FileTreeRowDetails(isDropTarget: true) => theme.dropTarget,
      FileTreeRowDetails(isSelected: true, isTreeFocused: true) =>
        theme.selection,
      FileTreeRowDetails(isSelected: true) => theme.selectionInactive,
      FileTreeRowDetails(isHovered: true, isPinned: false) => theme.hover,
      _ => null,
    };
    final squareTop = details.joinsAbove && background != null;
    final squareBottom = details.joinsBelow && background != null;
    final showFocus =
        details.isFocused && details.isTreeFocused && !details.isPinned;
    final topCorner = switch (squareTop) {
      true => Radius.zero,
      false => null,
    };
    final bottomCorner = switch (squareBottom) {
      true => Radius.zero,
      false => null,
    };

    return _Highlight(
      color: background,
      radius: theme.radius.copyWith(
        topLeft: topCorner,
        topRight: topCorner,
        bottomLeft: bottomCorner,
        bottomRight: bottomCorner,
      ),
      focus: switch (showFocus) {
        true => theme.focus,
        false => null,
      },
      fullRadius: theme.radius,
      inset: theme.highlightInset,
    );
  }

  List<Widget> _leading(bool rtl) {
    final node = details.node;
    final theme = details.theme;
    final open = node.isExpanded;
    final folderColor = switch (node.entry.isHidden) {
      true => theme.folderColor.withValues(alpha: .55),
      false => theme.folderColor,
    };
    final Widget entryIcon =
        icon ??
        switch (node.isFolder) {
          true => FolderIcon(
            color: folderColor,
            open: open,
            size: theme.iconSize,
          ),
          false => FileIcon(color: theme.fileColor, size: theme.iconSize),
        };
    final Widget chevron = switch (node) {
      FileTreeNode(isLoading: true) => _Spinner(
        color: theme.muted,
        size: theme.iconSize,
      ),
      FileTreeNode(isExpandable: true) => Transform.flip(
        flipX: rtl,
        child: ChevronIcon(
          color: theme.muted,
          open: open,
          size: theme.iconSize,
        ),
      ),
      _ => SizedBox.square(dimension: theme.iconSize),
    };
    // With one slot, a file holding nested files shows a chevron, as a
    // loading folder shows its spinner, so both read as something to open.
    final nestsFiles = node.isExpandable && !node.isFolder;

    return switch (theme.leading) {
      FileTreeLeading.chevronAndIcon => [
        chevron,
        SizedBox(width: theme.gap / 2),
        entryIcon,
      ],
      FileTreeLeading.icon when node.isLoading || nestsFiles => [chevron],
      FileTreeLeading.chevron when node.isExpandable || node.isLoading => [
        chevron,
      ],
      _ => [entryIcon],
    };
  }

  Widget _name() {
    final node = details.node;
    final theme = details.theme;
    final ink = switch (node.entry.isHidden) {
      true => theme.muted,
      false => theme.foreground,
    };
    final style = theme.textStyle.copyWith(color: ink).merge(nameStyle);
    if (details.isEditing) {
      return FileTreeNameField(details, style: style);
    }

    final name = node.name;
    final filter = details.filter;
    final at = switch (filter.isEmpty) {
      true => -1,
      false => name.toLowerCase().indexOf(filter),
    };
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
      ..color = theme.guide
      ..strokeWidth = 1;
    for (var level = 0; level < depth; level++) {
      final fromStart = theme.slotStart(level) + theme.iconSize / 2 + .5;
      final x = switch (rtl) {
        true => size.width - fromStart,
        false => fromStart,
      };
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
    final bounds = Rect.fromLTWH(
      inset,
      inset,
      size.width - inset * 2,
      size.height - inset * 2,
    );
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.width / 10
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(bounds, 0, math.pi * 1.4, false, paint);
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
    if (size == null) {
      return;
    }

    final rect = Rect.fromLTWH(
      offset.dx + decoration.inset,
      offset.dy,
      size.width - decoration.inset * 2,
      size.height,
    );
    if (decoration.color case final color?) {
      canvas.drawRRect(decoration.radius.toRRect(rect), Paint()..color = color);
    }
    if (decoration.focus case final focus?) {
      final outline = Paint()
        ..color = focus
        ..style = PaintingStyle.stroke;
      canvas.drawRRect(
        decoration.fullRadius.toRRect(rect.deflate(.5)),
        outline,
      );
    }
  }
}
