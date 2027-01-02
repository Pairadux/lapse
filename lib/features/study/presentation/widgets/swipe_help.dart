import 'package:lapse/core/theme/spacing.dart';
import 'package:lapse/features/study/domain/rating.dart';
import 'package:lapse/features/study/presentation/rating_style.dart';
import 'package:material_ui/material_ui.dart';

/// Shows where to swipe a card, for phones. It's a card itself, made to cover
/// the one being studied, with each rating on the side it's swiped to.
class SwipeHelp extends StatelessWidget {
  /// How much of the card's width and height each part may take: a third, so
  /// that none can cover another.
  static const _share = 1 / 3;

  /// Called when it's tapped.
  final VoidCallback onClose;

  const SwipeHelp({super.key, required this.onClose});

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: 'Close',
    child: GestureDetector(
      onTap: onClose,
      // Takes the swipes too, so they don't rate the card below.
      onPanStart: (_) {},
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(Spacing.lg),
          child: Stack(
            fit: StackFit.expand,
            children: [
              for (final rating in Rating.values) _buildRating(context, rating),
              Center(
                child: FractionallySizedBox(
                  widthFactor: _share,
                  child: Text(
                    'Tap a card to turn it over, then swipe',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyLarge,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  Widget _buildRating(BuildContext context, Rating rating) {
    final textTheme = Theme.of(context).textTheme;
    final side = switch (rating.swipe) {
      AxisDirection.up => Alignment.topCenter,
      AxisDirection.down => Alignment.bottomCenter,
      AxisDirection.left => Alignment.centerLeft,
      AxisDirection.right => Alignment.centerRight,
    };
    return FractionallySizedBox(
      alignment: side,
      widthFactor: _share,
      heightFactor: _share,
      // Smaller where there's little room, as with large text or on a phone
      // held sideways.
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: side,
        child: Column(
          children: [
            Icon(rating.swipeIcon, size: 32, color: rating.color),
            Text(
              rating.label,
              style: textTheme.titleMedium?.copyWith(
                color: rating.color,
                fontWeight: FontWeight.w600,
              ),
            ),
            Text(rating.meaning, style: textTheme.bodySmall),
          ],
        ),
      ),
    );
  }
}
