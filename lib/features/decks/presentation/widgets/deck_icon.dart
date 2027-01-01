import 'dart:ui';

import 'package:lapse/core/theme/app_colors.dart';
import 'package:lapse/core/theme/app_gradients.dart';
import 'package:lapse/core/widgets/dashed_outline.dart';
import 'package:lapse/core/widgets/echo_stack.dart';
import 'package:lapse/features/decks/domain/deck_with_counts.dart';
import 'package:material_ui/material_ui.dart';

/// A deck as a small stack of cards. It's solid while nothing is due, and
/// drifts apart and fades as more of the deck's started cards come due. A deck
/// without any is only an outline.
class DeckIcon extends StatelessWidget {
  static const _count = 4;

  /// How far apart the cards are, as shares of their width, with none and with
  /// all of the started cards due.
  static const _closedStep = .12;
  static const _driftedStep = .3;

  /// How solid the top card is with all of them due: as faint as the third card
  /// of a solid stack.
  static const _fadedOpacity = EchoStack.defaultFade * EchoStack.defaultFade;

  /// The share of the started cards that are due, or null if none were
  /// started, as in [DeckWithCounts.fadedShare].
  final double? fadedShare;
  final double size;

  const DeckIcon({super.key, required this.fadedShare, required this.size});

  @override
  Widget build(BuildContext context) {
    // Fills the icon once it has drifted apart.
    final cardWidth = EchoStack.widthToFit(
      size,
      count: _count,
      stepShare: _driftedStep,
    );
    return SizedBox.square(
      dimension: size,
      child: Center(
        child: switch (fadedShare) {
          null => DashedOutline(
            size: EchoStack.cardSizeOf(cardWidth),
            color: AppColors.textTertiary,
          ),
          final faded => EchoStack(
            cardWidth: cardWidth,
            count: _count,
            step: lerpDouble(_closedStep, _driftedStep, faded)! * cardWidth,
            fill: AppGradients.brand,
            opacity: lerpDouble(1, _fadedOpacity, faded)!,
          ),
        },
      ),
    );
  }
}
