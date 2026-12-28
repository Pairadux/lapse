import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:lapse/core/theme/app_colors.dart';
import 'package:lapse/core/theme/markdown_style.dart';
import 'package:lapse/core/theme/spacing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

/// One side of a study card: its Markdown text, centered, scrolling if it's
/// taller than the card.
class CardSide extends StatelessWidget {
  final String text;

  const CardSide({super.key, required this.text});

  @override
  Widget build(BuildContext context) {
    final textStyle = Theme.of(
      context,
    ).textTheme.headlineSmall!.copyWith(fontWeight: FontWeight.normal);

    return Card(
      child: LayoutBuilder(
        builder: (context, constraints) {
          return SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight),
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(Spacing.xl),
                  child: _buildText(context, textStyle),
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
