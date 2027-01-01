import 'package:flutter/widgets.dart';
import 'package:lapse/core/theme/spacing.dart';
import 'package:lapse/core/widgets/gradient_box.dart';

/// A card with [child] on it, and more cards behind it, like the logo's echoes.
class EchoStack extends StatelessWidget {
  /// Of the top card. The cards behind it make the stack larger.
  final Size cardSize;

  /// How much further right and down each card is than the one above it.
  final double step;
  final double radius;

  /// What each card is filled with, from the front.
  final List<Gradient> cards;

  final Widget? child;

  const EchoStack({
    super.key,
    required this.cardSize,
    required this.step,
    this.radius = Spacing.radiusMd,
    required this.cards,
    this.child,
  });

  @override
  Widget build(BuildContext context) {
    final depth = step * (cards.length - 1);
    return SizedBox(
      width: cardSize.width + depth,
      height: cardSize.height + depth,
      child: Stack(
        children: [
          for (var i = cards.length - 1; i >= 0; i--)
            Positioned.fromRect(
              rect: Offset(step * i, step * i) & cardSize,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(radius),
                child: GradientBox(
                  gradient: cards[i],
                  child: i == 0 ? Center(child: child) : null,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
