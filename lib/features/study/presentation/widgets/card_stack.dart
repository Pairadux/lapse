import 'dart:math';
import 'dart:ui' show lerpDouble;

import 'package:material_ui/material_ui.dart';
import 'package:lapse/core/theme/app_colors.dart';
import 'package:lapse/core/theme/spacing.dart';

/// Renders 1-2 "shadow" cards behind the [topCard] to create a stacked-deck
/// illusion.
class CardStack extends StatelessWidget {
  /// How much further right and down each card is than the one above it, and how
  /// much smaller, as a share of the top card.
  static const _step = 6.0;
  static const _shrink = .01;

  /// How solid each card is, from the top one down. The last one only shows
  /// while the top card leaves, when it takes the place of the one above it.
  static const _opacities = [1.0, .5, .3, .15];

  final Widget topCard;
  final int remainingCards;

  /// 0.0 = idle, 1.0 = top card fully dismissed.
  /// Until then, each shadow card moves into the place of the one above it.
  final double dismissProgress;

  /// How far the shadow cards have slid out from under the top card, from 0 to
  /// 1. At 0 they aren't there.
  final double spread;

  const CardStack({
    super.key,
    required this.topCard,
    required this.remainingCards,
    this.dismissProgress = 0.0,
    this.spread = 1,
  });

  @override
  Widget build(BuildContext context) {
    final lowest = _opacities.length - 1;
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = constraints.biggest;
        return Stack(
          clipBehavior: Clip.none,
          children: [
            if (spread > 0)
              for (var i = min(remainingCards - 1, lowest); i > 0; i--)
                if (i < lowest || dismissProgress > 0) _buildShadow(size, i),
            // Top card at origin. Key ensures Flutter preserves the subtree
            // (including FlipCard state) when shadow cards are added/removed
            // and the child index shifts.
            Positioned(
              key: const ValueKey('top_card'),
              top: 0,
              left: 0,
              width: size.width,
              height: size.height,
              child: topCard,
            ),
          ],
        );
      },
    );
  }

  /// The shadow card that has [cardsAbove] others on it.
  Widget _buildShadow(Size size, int cardsAbove) {
    final depth = (cardsAbove - dismissProgress) * spread;
    final shadow = size * (1 - _shrink * depth);
    return Positioned(
      top: size.height - shadow.height + _step * depth,
      left: size.width - shadow.width + _step * depth,
      width: shadow.width,
      height: shadow.height,
      child: Opacity(
        opacity: lerpDouble(
          _opacities[cardsAbove],
          _opacities[cardsAbove - 1],
          dismissProgress,
        )!,
        child: _ShadowCard(),
      ),
    );
  }
}

class _ShadowCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      // Match Flutter Card's default 4px margin so the shadow
      // aligns exactly with the real card during promotion.
      margin: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(Spacing.radiusLg),
        border: Border.all(color: AppColors.outlineVariant, width: 1),
      ),
    );
  }
}
