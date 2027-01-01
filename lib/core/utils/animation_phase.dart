import 'package:flutter/animation.dart';

/// Several steps on one timeline, each with its own start and length.
extension AnimationPhase on AnimationController {
  /// The step that begins at [start] and takes [length], from 0 to 1. Set the
  /// controller's duration first.
  Animation<double> phase({
    Duration start = Duration.zero,
    required Duration length,
    Curve curve = Curves.linear,
  }) {
    double share(Duration time) =>
        (time.inMicroseconds / duration!.inMicroseconds).clamp(0, 1);
    return drive(
      CurveTween(
        curve: Interval(share(start), share(start + length), curve: curve),
      ),
    );
  }
}
