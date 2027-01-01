import 'package:flutter/widgets.dart';
import 'package:lapse/core/widgets/echo_stack.dart';

/// The outline of a card that isn't there, as it would look in an [EchoStack].
class DashedOutline extends StatelessWidget {
  final Size size;
  final Color color;
  final Widget? child;

  const DashedOutline({
    super.key,
    required this.size,
    required this.color,
    this.child,
  });

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _DashPainter(color),
    child: SizedBox.fromSize(
      size: size,
      child: Center(child: child),
    ),
  );
}

class _DashPainter extends CustomPainter {
  final Color color;

  const _DashPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    const width = 1.5;
    final border = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          (Offset.zero & size).deflate(width / 2),
          Radius.circular(EchoStack.radiusOf(size) - width / 2),
        ),
      );
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..color = color;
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
  bool shouldRepaint(_DashPainter old) => old.color != color;
}
