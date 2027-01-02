import 'package:flutter/widgets.dart';

/// Moves [child] off to the left and fades it out, as a card rated with a
/// button or a key leaves.
class SlideAway extends StatelessWidget {
  /// From 0, in place, to 1, gone.
  final double progress;
  final Widget child;

  const SlideAway({super.key, required this.progress, required this.child});

  @override
  Widget build(BuildContext context) => FractionalTranslation(
    translation: Offset(-Curves.easeIn.transform(progress), 0),
    child: Opacity(opacity: 1 - progress, child: child),
  );
}
