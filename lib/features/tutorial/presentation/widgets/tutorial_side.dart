import 'package:lapse/core/theme/app_colors.dart';
import 'package:lapse/core/theme/spacing.dart';
import 'package:lapse/features/study/domain/rating.dart';
import 'package:lapse/features/study/presentation/rating_style.dart';
import 'package:material_ui/material_ui.dart';

/// One side of a tutorial card: its text in the middle, and what to do next at
/// the bottom.
class TutorialSide extends StatelessWidget {
  static const _arrowSize = 40.0;

  /// Above the text, if there is one.
  final Widget? picture;
  final String text;

  /// What to do next, and what that means.
  final String hint;
  final String? hintDetail;

  /// The rating the hint is about, for its color.
  final Rating? rating;

  /// Whether an arrow points to where the card is swiped for [rating].
  final bool showsArrow;

  /// For a large card: text of a larger size.
  final bool isLarge;

  const TutorialSide({
    super.key,
    this.picture,
    required this.text,
    required this.hint,
    this.hintDetail,
    this.rating,
    this.showsArrow = false,
    required this.isLarge,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final direction = showsArrow ? rating?.swipe : null;
    final arrow = Icon(
      rating?.swipeIcon,
      size: _arrowSize,
      color: rating?.color,
    );
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: Spacing.sm,
          vertical: Spacing.lg,
        ),
        child: Column(
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Padding(
                    // Clear of the arrows at the sides.
                    padding: const EdgeInsets.symmetric(
                      horizontal: _arrowSize + Spacing.sm,
                    ),
                    child: _ShrinkToFit(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (picture case final picture?) ...[
                            picture,
                            const SizedBox(height: Spacing.xl),
                          ],
                          Text(
                            text,
                            textAlign: TextAlign.center,
                            style:
                                (isLarge
                                        ? textTheme.headlineLarge
                                        : textTheme.headlineSmall)
                                    ?.copyWith(fontWeight: FontWeight.normal),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (direction != null && direction != AxisDirection.down)
                    Align(
                      alignment: switch (direction) {
                        AxisDirection.left => Alignment.centerLeft,
                        AxisDirection.right => Alignment.centerRight,
                        _ => Alignment.topCenter,
                      },
                      child: arrow,
                    ),
                ],
              ),
            ),
            // Below the text, not over it, and above the words it belongs to.
            if (direction == AxisDirection.down) arrow,
            Text(
              hint,
              textAlign: TextAlign.center,
              style: textTheme.titleMedium?.copyWith(
                color: rating?.color,
                fontWeight: FontWeight.w600,
              ),
            ),
            if (hintDetail case final detail?)
              Text(
                detail,
                textAlign: TextAlign.center,
                style: textTheme.bodyMedium?.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Centers [child] as wide as there's room, and makes it smaller if it's too
/// tall.
class _ShrinkToFit extends StatelessWidget {
  final Widget child;

  const _ShrinkToFit({required this.child});

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => Center(
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: SizedBox(width: constraints.maxWidth, child: child),
      ),
    ),
  );
}
