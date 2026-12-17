import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

import 'controller.dart';
import 'entry.dart';

/// What a [FileTreeView] row carries while it is dragged. Accept it in a
/// `DragTarget<FileTreeDragData>` to take drops from a tree elsewhere in
/// the app.
class FileTreeDragData {
  /// Creates drag data for a drag starting in [controller]'s tree.
  FileTreeDragData(this.controller);

  /// The tree the drag started in.
  final FileTreeController controller;

  /// The dragged entries: the selection when the dragged row was selected,
  /// otherwise that row alone. Set when the drag starts.
  List<FileTreeEntry> entries = const [];
}

/// A mouse drag that starts only once the pointer has moved a few pixels,
/// so clicks and double-clicks never turn into drags. Touch drags scroll.
class SlopDraggable<T extends Object> extends Draggable<T> {
  /// Creates a draggable like [Draggable].
  const SlopDraggable({
    super.key,
    required super.child,
    required super.feedback,
    super.data,
    super.dragAnchorStrategy,
    super.onDragStarted,
    super.onDragEnd,
    super.onDraggableCanceled,
    super.feedbackOffset,
  });

  @override
  MultiDragGestureRecognizer createRecognizer(
    GestureMultiDragStartCallback onStart,
  ) =>
      _SlopDragRecognizer(allowedButtonsFilter: allowedButtonsFilter)
        ..onStart = onStart;
}

class _SlopDragRecognizer extends MultiDragGestureRecognizer {
  _SlopDragRecognizer({super.allowedButtonsFilter})
    : super(
        debugOwner: null,
        supportedDevices: const {PointerDeviceKind.mouse},
      );

  @override
  MultiDragPointerState createNewPointerState(PointerDownEvent event) =>
      _SlopPointerState(event.position, event.kind, gestureSettings);

  @override
  String get debugDescription => 'drag after slop';
}

class _SlopPointerState extends MultiDragPointerState {
  _SlopPointerState(super.initialPosition, super.kind, super.gestureSettings);

  GestureMultiDragStartCallback? _starter;
  bool _pastSlop = false;

  @override
  void checkForResolutionAfterMove() {
    final slop = math.max(computeHitSlop(kind, gestureSettings), 6.0);
    final delta = pendingDelta;
    if (_pastSlop || delta == null || delta.distance <= slop) {
      return;
    }

    _pastSlop = true;
    final starter = _starter;
    if (starter == null) {
      resolve(GestureDisposition.accepted);
      return;
    }
    _starter = null;
    starter(initialPosition);
  }

  // Alone in the arena, the drag is accepted at once; it still waits for
  // the pointer to move past the slop before it starts.
  @override
  void accepted(GestureMultiDragStartCallback starter) {
    if (_pastSlop) {
      starter(initialPosition);
      return;
    }
    _starter = starter;
  }

  @override
  void dispose() {
    _starter = null;
    super.dispose();
  }
}

/// The label that follows the pointer while rows are dragged.
class DragLabel extends StatelessWidget {
  /// Creates a label for [data] in [style] over [background].
  const DragLabel({
    super.key,
    required this.data,
    required this.style,
    required this.background,
    required this.icon,
  });

  /// The rows being dragged.
  final FileTreeDragData data;

  /// The label's text style.
  final TextStyle style;

  /// The label's background.
  final Color background;

  /// The icon before the label.
  final Widget icon;

  @override
  Widget build(BuildContext context) {
    final entries = data.entries;
    final label = entries.length == 1
        ? entries.single.name
        : '${entries.length} items';
    return DecoratedBox(
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(6),
        boxShadow: const [
          BoxShadow(
            color: Color(0x40000000),
            blurRadius: 10,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            icon,
            const SizedBox(width: 6),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 240),
              child: Text(label, style: style, overflow: TextOverflow.ellipsis),
            ),
          ],
        ),
      ),
    );
  }
}
