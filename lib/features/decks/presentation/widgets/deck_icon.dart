import 'package:lapse/core/theme/app_colors.dart';
import 'package:lapse/core/widgets/dashed_outline.dart';
import 'package:lapse/core/widgets/echo_stack.dart';
import 'package:lapse/features/decks/domain/deck_with_counts.dart';
import 'package:material_ui/material_ui.dart';

/// A deck as a small stack of cards. It's solid while nothing is due, and
/// drifts apart and fades as more of the deck's started cards come due. A deck
/// without any is only an outline.
class DeckIcon extends StatelessWidget {
  /// The size this is drawn for. All lengths below grow with [size].
  static const _drawnSize = 48.0;
  static const _card = Size(20, 27);
  static const _radius = 4.0;

  final DeckWithCounts deck;
  final double size;

  const DeckIcon({super.key, required this.deck, required this.size});

  @override
  Widget build(BuildContext context) {
    final scale = size / _drawnSize;
    return SizedBox.square(
      dimension: size,
      child: Center(
        child: switch (deck.fadedShare) {
          null => DashedOutline(
            size: _card * scale,
            radius: _radius * scale,
            strokeWidth: 1.5 * scale,
            color: AppColors.textTertiary,
          ),
          final faded => EchoStack(
            cardSize: _card * scale,
            step: (2.4 + 3.6 * faded) * scale,
            radius: _radius * scale,
            cards: [
              _fill(1 - .62 * faded),
              _fill(.62 - .36 * faded),
              _fill(.4 - .24 * faded),
              _fill(.24 - .14 * faded),
            ],
          ),
        },
      ),
    );
  }

  /// The brand gradient, mixed with the background instead of see-through, so
  /// the cards don't show through each other.
  static Gradient _fill(double opacity) => LinearGradient(
    begin: Alignment.bottomLeft,
    end: Alignment.topRight,
    colors: [
      for (final color in [AppColors.primary, AppColors.secondary])
        Color.lerp(AppColors.surface, color, opacity)!,
    ],
  );
}
