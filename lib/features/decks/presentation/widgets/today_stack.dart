import 'package:lapse/core/theme/app_colors.dart';
import 'package:lapse/core/theme/app_gradients.dart';
import 'package:lapse/core/theme/app_theme.dart';
import 'package:lapse/core/theme/spacing.dart';
import 'package:lapse/core/utils/wide_window.dart';
import 'package:lapse/core/widgets/echo_stack.dart';
import 'package:lapse/features/study/domain/today.dart';
import 'package:material_ui/material_ui.dart';

/// Today's cards as a stack, with how many there are to study on top, or a
/// check once they're done. The stack is then closed up.
class TodayStack extends StatelessWidget {
  final Today today;

  const TodayStack(this.today, {super.key});

  @override
  Widget build(BuildContext context) {
    final cardWidth = isWideWindow(context) ? 78.0 : 60.0;
    // The check and the number are at most half as large as the card is wide.
    final contentSize = cardWidth / 2;
    if (today.isDone) {
      return EchoStack(
        cardWidth: cardWidth,
        count: 4,
        // Half as far apart as with cards to study, and half as faded.
        step: Spacing.xs,
        fade: (1 + EchoStack.defaultFade) / 2,
        fill: AppGradients.card,
        child: Icon(
          Icons.check,
          size: contentSize,
          color: AppColors.textOnPrimary,
        ),
      );
    }
    return EchoStack(
      cardWidth: cardWidth,
      // A card behind the top one means there's another to study.
      count: today.toStudy.clamp(1, 5),
      step: Spacing.sm,
      fill: AppGradients.card,
      child: Padding(
        // Long numbers shrink to keep this much room on each side.
        padding: EdgeInsets.symmetric(horizontal: cardWidth * .15),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            '${today.toStudy}',
            // The card keeps its size, so the number does too.
            textScaler: TextScaler.noScaling,
            style: AppTheme.headline.copyWith(
              fontSize: contentSize,
              height: 1,
              color: AppColors.textOnPrimary,
            ),
          ),
        ),
      ),
    );
  }
}
