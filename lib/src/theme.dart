import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'controller.dart';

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

/// Builds the icon for a row. [open] is true for an open folder.
typedef FileTreeIconBuilder =
    Widget Function(BuildContext context, FileTreeNode node, bool open);

/// How a [FileTreeView] looks. Every value has a default that works on
/// light and dark backgrounds; [FileTreeThemeData.fallback] picks them.
@immutable
class FileTreeThemeData {
  /// Creates a theme. Null values fall back to [FileTreeThemeData.fallback].
  const FileTreeThemeData({
    this.rowHeight,
    this.indent = 16,
    this.padding = const EdgeInsets.symmetric(horizontal: 6),
    this.iconSize = 16,
    this.gap = 6,
    this.textStyle,
    this.matchStyle,
    this.foreground,
    this.muted,
    this.hover,
    this.selection,
    this.selectionInactive,
    this.focus,
    this.guide,
    this.dropTarget,
    this.background,
    this.folderColor,
    this.fileColor,
    this.radius = const BorderRadius.all(Radius.circular(4)),
    this.highlightInset = 4,
    this.leading = FileTreeLeading.icon,
    this.iconBuilder,
    this.showGuides = true,
    this.stickyFolders = 5,
  });

  /// The height of every row. Defaults to 24 with a mouse and 40 on phones
  /// and tablets.
  final double? rowHeight;

  /// How far each level is indented.
  final double indent;

  /// Space at the start and end of every row.
  final EdgeInsets padding;

  /// The size of row icons and the folder chevron.
  final double iconSize;

  /// Space between the icon and the name.
  final double gap;

  /// The style of names. Defaults to the ambient [DefaultTextStyle].
  final TextStyle? textStyle;

  /// The style added to the part of a name that matches the filter.
  final TextStyle? matchStyle;

  /// The color of names and icons.
  final Color? foreground;

  /// The color of hidden entries, chevrons and messages.
  final Color? muted;

  /// The background of the row under the pointer.
  final Color? hover;

  /// The background of selected rows while the tree has focus.
  final Color? selection;

  /// The background of selected rows while the tree does not have focus.
  final Color? selectionInactive;

  /// The outline of the focused row while the tree has focus.
  final Color? focus;

  /// The color of indent guides.
  final Color? guide;

  /// The background of a folder that accepts the items being dragged.
  final Color? dropTarget;

  /// The opaque background behind pinned folders and the drag label.
  final Color? background;

  /// The color of the default folder icon.
  final Color? folderColor;

  /// The color of the default file icon.
  final Color? fileColor;

  /// The corners of row backgrounds.
  final BorderRadius radius;

  /// How far row backgrounds stay from the tree's sides, so their corners
  /// show. Selected rows next to each other join into one shape.
  final double highlightInset;

  /// What sits in the slot at the start of each row.
  final FileTreeLeading leading;

  /// Replaces the default painted icons.
  final FileTreeIconBuilder? iconBuilder;

  /// Whether to draw a line at each level inside open folders.
  final bool showGuides;

  /// How many open folders may stay pinned at the top while scrolling
  /// through their contents. 0 turns sticky folders off.
  final int stickyFolders;

  /// The defaults for [context]: its text style and brightness.
  static FileTreeThemeData fallback(BuildContext context) {
    final dark =
        MediaQuery.maybePlatformBrightnessOf(context) == Brightness.dark;
    final text = DefaultTextStyle.of(context).style;
    final ink =
        text.color ??
        (dark ? const Color(0xffe6e6e6) : const Color(0xff1f1f1f));
    final accent = dark ? const Color(0xff4c8dff) : const Color(0xff2563eb);
    final touch = switch (defaultTargetPlatform) {
      TargetPlatform.android ||
      TargetPlatform.iOS ||
      TargetPlatform.fuchsia => true,
      _ => false,
    };
    return FileTreeThemeData(
      rowHeight: touch ? 40 : 24,
      textStyle: text.copyWith(fontSize: touch ? 15 : 13, color: ink),
      matchStyle: TextStyle(fontWeight: FontWeight.w700, color: accent),
      foreground: ink,
      muted: ink.withValues(alpha: .55),
      hover: ink.withValues(alpha: .06),
      selection: accent.withValues(alpha: dark ? .35 : .18),
      selectionInactive: ink.withValues(alpha: .10),
      focus: accent,
      guide: ink.withValues(alpha: .14),
      dropTarget: accent.withValues(alpha: .22),
      background: dark ? const Color(0xff1f1f22) : const Color(0xffffffff),
      folderColor: dark ? const Color(0xffe8b04b) : const Color(0xffd99a26),
      fileColor: ink.withValues(alpha: .7),
    );
  }

  /// This theme with null values taken from [other].
  FileTreeThemeData merge(FileTreeThemeData other) => FileTreeThemeData(
    rowHeight: rowHeight ?? other.rowHeight,
    indent: indent,
    padding: padding,
    iconSize: iconSize,
    gap: gap,
    textStyle: other.textStyle?.merge(textStyle) ?? textStyle,
    matchStyle: other.matchStyle?.merge(matchStyle) ?? matchStyle,
    foreground: foreground ?? other.foreground,
    muted: muted ?? other.muted,
    hover: hover ?? other.hover,
    selection: selection ?? other.selection,
    selectionInactive: selectionInactive ?? other.selectionInactive,
    focus: focus ?? other.focus,
    guide: guide ?? other.guide,
    dropTarget: dropTarget ?? other.dropTarget,
    background: background ?? other.background,
    folderColor: folderColor ?? other.folderColor,
    fileColor: fileColor ?? other.fileColor,
    radius: radius,
    highlightInset: highlightInset,
    leading: leading,
    iconBuilder: iconBuilder ?? other.iconBuilder,
    showGuides: showGuides,
    stickyFolders: stickyFolders,
  );

  @override
  bool operator ==(Object other) =>
      other is FileTreeThemeData &&
      other.rowHeight == rowHeight &&
      other.indent == indent &&
      other.padding == padding &&
      other.iconSize == iconSize &&
      other.gap == gap &&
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
      other.background == background &&
      other.folderColor == folderColor &&
      other.fileColor == fileColor &&
      other.radius == radius &&
      other.highlightInset == highlightInset &&
      other.leading == leading &&
      other.iconBuilder == iconBuilder &&
      other.showGuides == showGuides &&
      other.stickyFolders == stickyFolders;

  @override
  int get hashCode => Object.hashAll([
    rowHeight,
    indent,
    padding,
    iconSize,
    gap,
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
    background,
    folderColor,
    fileColor,
    radius,
    highlightInset,
    leading,
    iconBuilder,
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

  /// The nearest theme, completed with the defaults for [context].
  static FileTreeThemeData of(BuildContext context) {
    final theme = context.dependOnInheritedWidgetOfExactType<FileTreeTheme>();
    final fallback = FileTreeThemeData.fallback(context);
    return theme == null ? fallback : theme.data.merge(fallback);
  }

  @override
  bool updateShouldNotify(FileTreeTheme oldWidget) => oldWidget.data != data;
}
