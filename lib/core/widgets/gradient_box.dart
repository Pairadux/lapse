import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// Fills its area with [gradient], like `DecoratedBox`, but works around an
/// Impeller precision bug.
///
/// Flutter 3.50's Impeller computes rectangle gradients at medium precision.
/// GPUs that run that as 16-bit floats (AMD with Mesa on Linux, for one)
/// overflow once a gradient spans more than about 256 px, and the fill snaps
/// to its end color with a hard edge (flutter/flutter#195159). This paints the
/// gradient into a box at most [maxPaintedSide] px long and scales it up, which
/// keeps the math in range at the cost of faint banding.
///
/// Fixed upstream by flutter/flutter#196997, first released in 3.52. After
/// upgrading, replace this with a plain `DecoratedBox`.
class GradientBox extends StatelessWidget {
  /// Longest side, in logical pixels, the gradient is painted at before it is
  /// scaled up. Gradient math then peaks near 2 × 128² = 32,768, well under
  /// the 16-bit float limit of 65,504.
  static const double maxPaintedSide = 128;

  final Gradient gradient;
  final Widget? child;

  const GradientBox({super.key, required this.gradient, this.child});

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _ScaledGradientPainter(gradient),
      size: Size.infinite,
      child: child,
    );
  }
}

class _ScaledGradientPainter extends CustomPainter {
  final Gradient gradient;

  const _ScaledGradientPainter(this.gradient);

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final scale = math.max(1.0, size.longestSide / GradientBox.maxPaintedSide);
    final rect = Offset.zero & size / scale;
    canvas
      ..save()
      ..scale(scale)
      ..drawRect(rect, Paint()..shader = gradient.createShader(rect))
      ..restore();
  }

  @override
  bool shouldRepaint(_ScaledGradientPainter oldDelegate) =>
      oldDelegate.gradient != gradient;
}
