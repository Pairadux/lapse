import 'package:lapse/core/theme/spacing.dart';
import 'package:lapse/features/study/presentation/widgets/card_side.dart';
import 'package:material_ui/material_ui.dart';

/// A card of a comfortable size in the middle of the window, with the rating
/// buttons right below it.
class DesktopStudyLayout extends StatelessWidget {
  /// How wide the card and what's around it get, with the space at the sides.
  static final maxWidth = CardSide.largestSize.width + 2 * Spacing.lg;

  final Widget card;
  final Widget buttons;

  const DesktopStudyLayout({
    super.key,
    required this.card,
    required this.buttons,
  });

  @override
  Widget build(BuildContext context) => Center(
    child: ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth),
      child: Padding(
        padding: const EdgeInsets.all(Spacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: CardSide.largestSize.height,
                ),
                child: card,
              ),
            ),
            const SizedBox(height: Spacing.xxl),
            buttons,
          ],
        ),
      ),
    ),
  );
}
