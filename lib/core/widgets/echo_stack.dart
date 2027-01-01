import 'package:flutter/widgets.dart';
import 'package:lapse/core/theme/app_gradients.dart';
import 'package:lapse/core/theme/spacing.dart';
import 'package:lapse/core/widgets/gradient_box.dart';

/// A card with [child] on it, and more cards fading out behind it like the
/// logo's echoes.
class EchoStack extends StatelessWidget {
  /// Of the top card. The cards behind it make the stack larger.
  final Size cardSize;

  /// How much further right and down each card is than the one above it.
  final double step;

  /// How solid each card behind the top one is, from the front.
  final List<double> echoes;

  final Widget child;

  const EchoStack({
    super.key,
    required this.cardSize,
    required this.step,
    required this.echoes,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final depth = step * echoes.length;
    return SizedBox(
      width: cardSize.width + depth,
      height: cardSize.height + depth,
      child: Stack(
        children: [
          for (var i = echoes.length; i > 0; i--)
            _buildCard(
              offset: step * i,
              opacity: echoes[i - 1],
              gradient: AppGradients.study,
            ),
          _buildCard(
            offset: 0,
            opacity: 1,
            gradient: AppGradients.topCard,
            child: child,
          ),
        ],
      ),
    );
  }

  Widget _buildCard({
    required double offset,
    required double opacity,
    required Gradient gradient,
    Widget? child,
  }) => Positioned.fromRect(
    rect: Offset(offset, offset) & cardSize,
    child: Opacity(
      opacity: opacity,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(Spacing.radiusMd),
        child: GradientBox(
          gradient: gradient,
          child: Center(child: child),
        ),
      ),
    ),
  );
}
