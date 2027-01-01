import 'package:flutter/widgets.dart';

/// The outline of a card that isn't there yet.
class DashedOutline extends StatelessWidget {
  final Size size;
  final double radius;
  final double strokeWidth;
  final Color color;

  const DashedOutline({
    super.key,
    required this.size,
    required this.radius,
    required this.strokeWidth,
    required this.color,
  });

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: size, painter: _DashPainter(this));
}

class _DashPainter extends CustomPainter {
  final DashedOutline outline;

  const _DashPainter(this.outline);

  @override
  void paint(Canvas canvas, Size size) {
    final width = outline.strokeWidth;
    final border = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          (Offset.zero & size).deflate(width / 2),
          Radius.circular(outline.radius - width / 2),
        ),
      );
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..color = outline.color;
    for (final line in border.computeMetrics()) {
      // Dashes and gaps of the same length that come out even all around.
      final count = (line.length / (width * 4)).round();
      final period = line.length / count;
      for (var i = 0; i < count; i++) {
        canvas.drawPath(line.extractPath(period * i, period * (i + .5)), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashPainter old) =>
      old.outline.radius != outline.radius ||
      old.outline.strokeWidth != outline.strokeWidth ||
      old.outline.color != outline.color;
}
