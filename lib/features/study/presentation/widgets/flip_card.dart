import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

/// How a card lies that has turned over by [share], from 0 to 1, along [axis],
/// seen from [distance] away. Show its front up to one half, and its back from
/// there on.
Matrix4 cardTurn(double share, {required Axis axis, double distance = 1000}) {
  // Front: rotates 0 → π/2 (disappears at edge).
  // Back: rotates -π/2 → 0 (appears from edge, un-mirrored).
  final angle = (share < 0.5 ? share : share - 1) * math.pi;
  final transform = Matrix4.identity()..setEntry(3, 2, 1 / distance);
  return switch (axis) {
    Axis.vertical => transform..rotateX(angle),
    Axis.horizontal => transform..rotateY(angle),
  };
}

/// A card that turns over, to its back side and to the front again.
///
/// Tap to flip, either way. The animation is a subtle 3D rotation (~250ms).
/// Front and back content swap at the midpoint so the back reads correctly
/// (not mirrored).
///
/// The flip axis adapts to aspect ratio: horizontal flip (rotateY) in
/// portrait, vertical flip (rotateX) in landscape. This keeps the
/// rotation along the shorter axis, avoiding a jarring wide-arc sweep.
class FlipCard extends StatefulWidget {
  /// How long a card takes to turn over, and how it speeds up and slows down.
  static const turnTime = Durations.medium1;
  static const turnCurve = Curves.easeInOut;

  final Widget front;
  final Widget back;
  final bool isFlipped;
  final VoidCallback onFlip;

  /// Called when the card is pressed and held. Null while that does nothing.
  final VoidCallback? onHold;
  final Duration duration;

  const FlipCard({
    super.key,
    required this.front,
    required this.back,
    required this.isFlipped,
    required this.onFlip,
    this.onHold,
    this.duration = turnTime,
  });

  @override
  State<FlipCard> createState() => _FlipCardState();
}

class _FlipCardState extends State<FlipCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: widget.duration);
    _animation = CurvedAnimation(
      parent: _controller,
      curve: FlipCard.turnCurve,
    );
  }

  @override
  void didUpdateWidget(FlipCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isFlipped != oldWidget.isFlipped) {
      if (widget.isFlipped) {
        _controller.forward();
      } else {
        _controller.reverse();
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final useVerticalFlip = size.width > size.height;

    return GestureDetector(
      onTap: () {
        HapticFeedback.lightImpact();
        widget.onFlip();
      },
      onLongPress: switch (widget.onHold) {
        null => null,
        final onHold => () {
          HapticFeedback.lightImpact();
          onHold();
        },
      },
      child: AnimatedBuilder(
        animation: _animation,
        builder: (context, child) {
          final value = _animation.value;
          return Transform(
            alignment: Alignment.center,
            transform: cardTurn(
              value,
              axis: useVerticalFlip ? Axis.vertical : Axis.horizontal,
            ),
            child: value < 0.5 ? widget.front : widget.back,
          );
        },
      ),
    );
  }
}
