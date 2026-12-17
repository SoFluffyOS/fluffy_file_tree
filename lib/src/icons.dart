import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// A painted folder, closed or [open], that needs no icon font.
class FolderIcon extends StatelessWidget {
  /// Creates a folder icon of [size] in [color].
  const FolderIcon({
    super.key,
    required this.color,
    this.open = false,
    this.size = 16,
  });

  /// The folder's color.
  final Color color;

  /// Whether to draw the folder open.
  final bool open;

  /// The icon's width and height.
  final double size;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.square(size),
    painter: _FolderPainter(color, open),
  );
}

/// A painted page with a folded corner, that needs no icon font.
class FileIcon extends StatelessWidget {
  /// Creates a file icon of [size] in [color].
  const FileIcon({super.key, required this.color, this.size = 16});

  /// The page's color.
  final Color color;

  /// The icon's width and height.
  final double size;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: _FilePainter(color));
}

/// A painted chevron that turns from pointing right to pointing down.
class ChevronIcon extends StatelessWidget {
  /// Creates a chevron of [size] in [color], pointing down when [open].
  const ChevronIcon({
    super.key,
    required this.color,
    required this.open,
    this.size = 16,
  });

  /// The chevron's color.
  final Color color;

  /// Whether it points down.
  final bool open;

  /// The icon's width and height.
  final double size;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(end: open ? 1 : 0),
    duration: const Duration(milliseconds: 120),
    builder: (context, turn, _) => Transform.rotate(
      angle: turn * math.pi / 2,
      child: CustomPaint(
        size: Size.square(size),
        painter: _ChevronPainter(color),
      ),
    ),
  );
}

class _FolderPainter extends CustomPainter {
  const _FolderPainter(this.color, this.open);

  final Color color;
  final bool open;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 16;
    final back = Path()
      ..moveTo(1.5 * s, 3.5 * s)
      ..lineTo(6 * s, 3.5 * s)
      ..lineTo(7.5 * s, 5 * s)
      ..lineTo(14.5 * s, 5 * s)
      ..lineTo(14.5 * s, 13 * s)
      ..lineTo(1.5 * s, 13 * s)
      ..close();
    canvas.drawPath(back, Paint()..color = color.withValues(alpha: .75));
    final front = open
        ? (Path()
            ..moveTo(3 * s, 7 * s)
            ..lineTo(15.5 * s, 7 * s)
            ..lineTo(13.5 * s, 13 * s)
            ..lineTo(1.5 * s, 13 * s)
            ..close())
        : (Path()..addRRect(
            RRect.fromLTRBR(
              1.5 * s,
              6.5 * s,
              14.5 * s,
              13 * s,
              Radius.circular(1.2 * s),
            ),
          ));
    canvas.drawPath(front, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_FolderPainter old) =>
      old.color != color || old.open != open;
}

class _FilePainter extends CustomPainter {
  const _FilePainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 16;
    final page = Path()
      ..moveTo(3.5 * s, 1.5 * s)
      ..lineTo(9.5 * s, 1.5 * s)
      ..lineTo(12.5 * s, 4.5 * s)
      ..lineTo(12.5 * s, 14.5 * s)
      ..lineTo(3.5 * s, 14.5 * s)
      ..close()
      ..moveTo(9.5 * s, 1.5 * s)
      ..lineTo(9.5 * s, 4.5 * s)
      ..lineTo(12.5 * s, 4.5 * s);
    canvas.drawPath(
      page,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2 * s
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_FilePainter old) => old.color != color;
}

class _ChevronPainter extends CustomPainter {
  const _ChevronPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 16;
    final path = Path()
      ..moveTo(6.5 * s, 4.5 * s)
      ..lineTo(10 * s, 8 * s)
      ..lineTo(6.5 * s, 11.5 * s);
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4 * s
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_ChevronPainter old) => old.color != color;
}
