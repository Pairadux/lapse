import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:lapse/core/theme/app_colors.dart';
import 'package:lapse/core/theme/markdown_style.dart';
import 'package:lapse/core/theme/spacing.dart';
import 'package:lapse/features/study/presentation/widgets/shrink_text_to_fit.dart';
import 'package:lapse/features/study/presentation/widgets/swipeable_card.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

/// One side of a study card: its Markdown text, centered, scrolling if it's
/// taller than the card.
///
/// With [shrinkToFit], long text is first made smaller so that it fits. Phones
/// use this, because cards are rated there by swiping, and a card that scrolls
/// needs up and down swipes for itself.
class CardSide extends StatelessWidget {
  /// The smallest size text is shrunk to. The normal size is 24.
  static const _minFontSize = 15.0;

  final String text;
  final bool shrinkToFit;

  const CardSide({super.key, required this.text, required this.shrinkToFit});

  @override
  Widget build(BuildContext context) {
    final textStyle = Theme.of(
      context,
    ).textTheme.headlineSmall!.copyWith(fontWeight: FontWeight.normal);

    return Card(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final body = _buildText(context, textStyle);
          return SingleChildScrollView(
            child: SwipeFromScrollEdge(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(Spacing.xl),
                    child: shrinkToFit
                        ? ShrinkTextToFit(
                            maxHeight: constraints.maxHeight - 2 * Spacing.xl,
                            maxFontSize: textStyle.fontSize!,
                            minFontSize: _minFontSize,
                            child: body,
                          )
                        : body,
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
    return MarkdownBody(
      data: text,
      // Show Enter as a new line, as the editor's text field does.
      softLineBreak: true,
      onTapLink: (text, href, title) {
        if (href != null) launchUrl(Uri.parse(href));
      },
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
