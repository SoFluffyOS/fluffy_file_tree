import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// What sits in the slot at the start of each row.
enum FileTreeLeading {
  /// One slot: folders show an open or closed folder icon and files their
  /// own icon, so every name lines up.
  icon,

  /// One slot: folders show a chevron and files their icon.
  chevron,

  /// Two slots: a chevron, then the icon. Files leave the chevron's slot
  /// empty.
  chevronAndIcon,
}

/// How a [FileTreeView] looks.
///
/// `const FileTreeThemeData()` is a light theme for a mouse;
/// [FileTreeThemeData.dark] is its dark twin, and [FileTreeThemeData.of]
/// picks one for a context. Change any value with [copyWith].
@immutable
class FileTreeThemeData {
  /// Creates a theme. The defaults are a light theme for a mouse.
  const FileTreeThemeData({
    this.rowHeight = 24,
    this.indent = 16,
    this.padding = 6,
    this.iconSize = 16,
    this.gap = 6,
    this.leading = FileTreeLeading.icon,
    this.textStyle = const TextStyle(fontSize: 13),
    this.matchStyle = const TextStyle(
      fontWeight: FontWeight.w700,
      color: Color(0xff2563eb),
    ),
    this.foreground = const Color(0xff1f1f1f),
    this.muted = const Color(0x8c1f1f1f),
    this.hover = const Color(0x0f1f1f1f),
    this.selection = const Color(0x2e2563eb),
    this.selectionInactive = const Color(0x1a1f1f1f),
    this.focus = const Color(0xff2563eb),
    this.guide = const Color(0x241f1f1f),
    this.dropTarget = const Color(0x382563eb),
    this.error = const Color(0xffd92d20),
    this.background = const Color(0xffffffff),
    this.folderColor = const Color(0xffd99a26),
    this.fileColor = const Color(0xb31f1f1f),
    this.radius = const BorderRadius.all(Radius.circular(4)),
    this.highlightInset = 4,
    this.showGuides = true,
    this.stickyFolders = 5,
  });

  /// A dark theme for a mouse.
  const FileTreeThemeData.dark({
    this.rowHeight = 24,
    this.indent = 16,
    this.padding = 6,
    this.iconSize = 16,
    this.gap = 6,
    this.leading = FileTreeLeading.icon,
    this.textStyle = const TextStyle(fontSize: 13),
    this.matchStyle = const TextStyle(
      fontWeight: FontWeight.w700,
      color: Color(0xff6ea2ff),
    ),
    this.foreground = const Color(0xffe6e6e6),
    this.muted = const Color(0x8ce6e6e6),
    this.hover = const Color(0x12e6e6e6),
    this.selection = const Color(0x594c8dff),
    this.selectionInactive = const Color(0x1fe6e6e6),
    this.focus = const Color(0xff4c8dff),
    this.guide = const Color(0x29e6e6e6),
    this.dropTarget = const Color(0x474c8dff),
    this.error = const Color(0xffff6b5e),
    this.background = const Color(0xff1f1f22),
    this.folderColor = const Color(0xffe8b04b),
    this.fileColor = const Color(0xb3e6e6e6),
    this.radius = const BorderRadius.all(Radius.circular(4)),
    this.highlightInset = 4,
    this.showGuides = true,
    this.stickyFolders = 5,
  });

  /// The theme for [context]: light or dark from its brightness, taller
  /// rows on phones and tablets, and names in its default text style.
  factory FileTreeThemeData.of(BuildContext context) {
    final dark =
        MediaQuery.maybePlatformBrightnessOf(context) == Brightness.dark;
    final touch = switch (defaultTargetPlatform) {
      TargetPlatform.android ||
      TargetPlatform.iOS ||
      TargetPlatform.fuchsia => true,
      _ => false,
    };
    final base = switch (dark) {
      true => const FileTreeThemeData.dark(),
      false => const FileTreeThemeData(),
    };
    final ambient = DefaultTextStyle.of(context).style;
    final ink = ambient.color ?? base.foreground;

    return base.copyWith(
      rowHeight: switch (touch) {
        true => 40,
        false => 24,
      },
      textStyle: ambient.copyWith(
        fontSize: switch (touch) {
          true => 15,
          false => 13,
        },
        color: ink,
      ),
      foreground: ink,
      muted: ink.withValues(alpha: .55),
      fileColor: ink.withValues(alpha: .7),
    );
  }

  /// The height of every row, before text scaling adds to it.
  final double rowHeight;

  /// How far each level is indented.
  final double indent;

  /// Space at the start and end of every row.
  final double padding;

  /// The size of row icons and chevrons.
  final double iconSize;

  /// Space between the leading slot and the name.
  final double gap;

  /// What sits in the slot at the start of each row.
  final FileTreeLeading leading;

  /// The style of names.
  final TextStyle textStyle;

  /// The style added to the part of a name that matches the filter.
  final TextStyle matchStyle;

  /// The color of names.
  final Color foreground;

  /// The color of hidden entries, chevrons and messages.
  final Color muted;

  /// The background of the row under the pointer.
  final Color hover;

  /// The background of selected rows while the tree has focus.
  final Color selection;

  /// The background of selected rows while the tree does not have focus.
  final Color selectionInactive;

  /// The outline of the focused row, and the name field's cursor.
  final Color focus;

  /// The color of indent guides.
  final Color guide;

  /// The background of a folder that accepts the items being dragged.
  final Color dropTarget;

  /// The color of problems: a folder that could not open, a name that
  /// cannot be used.
  final Color error;

  /// The opaque background behind pinned folders and the drag label.
  final Color background;

  /// The color of the default folder icon.
  final Color folderColor;

  /// The color of the default file icon.
  final Color fileColor;

  /// The corners of row backgrounds.
  final BorderRadius radius;

  /// How far row backgrounds stay from the tree's sides, so their corners
  /// show. Selected rows next to each other join into one shape.
  final double highlightInset;

  /// Whether to draw a line at each level inside open folders.
  final bool showGuides;

  /// How many open folders may stay pinned at the top while scrolling
  /// through their contents. 0 turns sticky folders off.
  final int stickyFolders;

  /// Where the leading slot of a row at [depth] starts, from the row's
  /// start edge. A click on the first [iconSize] of it opens or closes the
  /// row.
  double slotStart(int depth) => padding + depth * indent;

  /// The width of a row's leading slots.
  double get slotWidth => switch (leading) {
    FileTreeLeading.chevronAndIcon => iconSize * 2 + gap / 2,
    _ => iconSize,
  };

  /// A copy with the given values replaced.
  FileTreeThemeData copyWith({
    double? rowHeight,
    double? indent,
    double? padding,
    double? iconSize,
    double? gap,
    FileTreeLeading? leading,
    TextStyle? textStyle,
    TextStyle? matchStyle,
    Color? foreground,
    Color? muted,
    Color? hover,
    Color? selection,
    Color? selectionInactive,
    Color? focus,
    Color? guide,
    Color? dropTarget,
    Color? error,
    Color? background,
    Color? folderColor,
    Color? fileColor,
    BorderRadius? radius,
    double? highlightInset,
    bool? showGuides,
    int? stickyFolders,
  }) => FileTreeThemeData(
    rowHeight: rowHeight ?? this.rowHeight,
    indent: indent ?? this.indent,
    padding: padding ?? this.padding,
    iconSize: iconSize ?? this.iconSize,
    gap: gap ?? this.gap,
    leading: leading ?? this.leading,
    textStyle: textStyle ?? this.textStyle,
    matchStyle: matchStyle ?? this.matchStyle,
    foreground: foreground ?? this.foreground,
    muted: muted ?? this.muted,
    hover: hover ?? this.hover,
    selection: selection ?? this.selection,
    selectionInactive: selectionInactive ?? this.selectionInactive,
    focus: focus ?? this.focus,
    guide: guide ?? this.guide,
    dropTarget: dropTarget ?? this.dropTarget,
    error: error ?? this.error,
    background: background ?? this.background,
    folderColor: folderColor ?? this.folderColor,
    fileColor: fileColor ?? this.fileColor,
    radius: radius ?? this.radius,
    highlightInset: highlightInset ?? this.highlightInset,
    showGuides: showGuides ?? this.showGuides,
    stickyFolders: stickyFolders ?? this.stickyFolders,
  );

  @override
  bool operator ==(Object other) =>
      other is FileTreeThemeData &&
      other.rowHeight == rowHeight &&
      other.indent == indent &&
      other.padding == padding &&
      other.iconSize == iconSize &&
      other.gap == gap &&
      other.leading == leading &&
      other.textStyle == textStyle &&
      other.matchStyle == matchStyle &&
      other.foreground == foreground &&
      other.muted == muted &&
      other.hover == hover &&
      other.selection == selection &&
      other.selectionInactive == selectionInactive &&
      other.focus == focus &&
      other.guide == guide &&
      other.dropTarget == dropTarget &&
      other.error == error &&
      other.background == background &&
      other.folderColor == folderColor &&
      other.fileColor == fileColor &&
      other.radius == radius &&
      other.highlightInset == highlightInset &&
      other.showGuides == showGuides &&
      other.stickyFolders == stickyFolders;

  @override
  int get hashCode => Object.hashAll([
    rowHeight,
    indent,
    padding,
    iconSize,
    gap,
    leading,
    textStyle,
    matchStyle,
    foreground,
    muted,
    hover,
    selection,
    selectionInactive,
    focus,
    guide,
    dropTarget,
    error,
    background,
    folderColor,
    fileColor,
    radius,
    highlightInset,
    showGuides,
    stickyFolders,
  ]);
}

/// Gives the [FileTreeView]s below it a [FileTreeThemeData].
class FileTreeTheme extends InheritedWidget {
  /// Applies [data] to the trees in [child].
  const FileTreeTheme({super.key, required this.data, required super.child});

  /// The theme for the trees below.
  final FileTreeThemeData data;

  /// The nearest theme, or [FileTreeThemeData.of] when there is none.
  static FileTreeThemeData of(BuildContext context) {
    final theme = context.dependOnInheritedWidgetOfExactType<FileTreeTheme>();
    if (theme == null) {
      return FileTreeThemeData.of(context);
    }

    return theme.data;
  }

  @override
  bool updateShouldNotify(FileTreeTheme oldWidget) => oldWidget.data != data;
}
