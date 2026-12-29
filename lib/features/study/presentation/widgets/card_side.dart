import 'package:lapse/core/theme/app_colors.dart';
import 'package:lapse/core/theme/markdown_style.dart';
import 'package:lapse/core/theme/spacing.dart';
import 'package:lapse/features/cards/presentation/widgets/card_markdown.dart';
import 'package:lapse/features/study/presentation/widgets/shrink_text_to_fit.dart';
import 'package:lapse/features/study/presentation/widgets/swipeable_card.dart';
import 'package:material_ui/material_ui.dart';

/// How large a card's text is drawn. The normal size is 24.
enum CardTextSize {
  /// Normal, and smaller if that keeps a long card from scrolling. Phones rate
  /// cards by swiping, and a card that scrolls needs up and down swipes for
  /// itself.
  phone(largest: 24, smallest: 15, maxShare: 1),

  /// Large for a word, less so for a sentence, and normal for anything longer.
  desktop(largest: 60, smallest: 24, maxShare: 0.25);

  final double largest;
  final double smallest;

  /// How much of the card's height text may take before it's made smaller.
  final double maxShare;

  const CardTextSize({
    required this.largest,
    required this.smallest,
    required this.maxShare,
  });
}

/// One side of a study card: its Markdown text, centered, scrolling if it's
/// taller than the card.
class CardSide extends StatelessWidget {
  final String text;
  final CardTextSize textSize;

  const CardSide({super.key, required this.text, required this.textSize});

  @override
  Widget build(BuildContext context) {
    final textStyle = Theme.of(
      context,
    ).textTheme.headlineSmall!.copyWith(fontWeight: FontWeight.normal);

    return Card(
      child: LayoutBuilder(
        builder: (context, constraints) {
          return SingleChildScrollView(
            child: SwipeFromScrollEdge(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(Spacing.xl),
                    child: ShrinkTextToFit(
                      maxHeight:
                          (constraints.maxHeight - 2 * Spacing.xl) *
                          textSize.maxShare,
                      maxFontSize: textSize.largest,
                      minFontSize: textSize.smallest,
                      normalFontSize: textStyle.fontSize!,
                      child: _buildText(context, textStyle),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildText(BuildContext context, TextStyle textStyle) {
    return CardMarkdown(
      text: text,
      styleSheet: appMarkdownStyleSheet(context).copyWith(
        p: textStyle,
        strong: textStyle.copyWith(fontWeight: FontWeight.bold),
        textAlign: WrapAlignment.center,
        listBullet: textStyle,
        blockquote: textStyle.copyWith(color: AppColors.textSecondary),
      ),
    );
  }
}
