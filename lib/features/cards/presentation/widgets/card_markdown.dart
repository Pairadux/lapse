import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:lapse/core/theme/app_colors.dart';
import 'package:lapse/core/theme/markdown_style.dart';
import 'package:lapse/features/cards/domain/japanese_markdown.dart';
import 'package:lapse/features/cards/presentation/widgets/furigana_text.dart';
import 'package:markdown/markdown.dart' as md;
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

/// A card's text as it's meant to be read: Markdown, with furigana above its
/// kanji. Every place that shows formatted card text uses this.
class CardMarkdown extends StatelessWidget {
  final String text;
  final MarkdownStyleSheet styleSheet;

  const CardMarkdown({super.key, required this.text, required this.styleSheet});

  @override
  Widget build(BuildContext context) {
    final furigana = _FuriganaBuilder(quoteStyle: styleSheet.blockquote);
    return _CardBody(
      data: text,
      // Show Enter as a new line, as the editor's text field does.
      softLineBreak: true,
      onTapLink: (text, href, title) {
        if (href != null) launchUrl(Uri.parse(href));
      },
      inlineSyntaxes: [FuriganaSyntax(), JapaneseEmphasisSyntax()],
      builders: {
        FuriganaSyntax.tag: furigana,
        _quoteTag: furigana,
        'pre': _CodeBlockBuilder(styleSheet),
      },
      styleSheet: styleSheet,
    );
  }
}

/// A card's text the way a side of the card shows it: centered, with its main
/// text in [style].
class CenteredCardMarkdown extends StatelessWidget {
  final String text;
  final TextStyle style;

  const CenteredCardMarkdown({
    super.key,
    required this.text,
    required this.style,
  });

  @override
  Widget build(BuildContext context) => CardMarkdown(
    text: text,
    styleSheet: appMarkdownStyleSheet(context).copyWith(
      p: style,
      strong: style.copyWith(fontWeight: FontWeight.bold),
      textAlign: WrapAlignment.center,
      listBullet: style,
      blockquote: style.copyWith(color: AppColors.textSecondary),
    ),
  );
}

/// Lines up the paragraphs of centered text in the middle.
///
/// `flutter_markdown_plus` centers the lines within a paragraph, but puts the
/// paragraphs themselves on the left, so a short one starts where the longest
/// does.
class _CardBody extends MarkdownBody {
  const _CardBody({
    required super.data,
    super.softLineBreak,
    super.onTapLink,
    super.inlineSyntaxes,
    super.builders,
    super.styleSheet,
  });

  @override
  Widget build(BuildContext context, List<Widget>? children) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: styleSheet?.textAlign == WrapAlignment.center
        ? CrossAxisAlignment.center
        : CrossAxisAlignment.start,
    children: children ?? const [],
  );
}

const _quoteTag = 'blockquote';

/// Draws furigana in the style of the text around it.
///
/// `flutter_markdown_plus` gives all text in a quote [quoteStyle], but passes
/// builders the style from outside it, so this also listens for quotes.
class _FuriganaBuilder extends MarkdownElementBuilder {
  final TextStyle? quoteStyle;
  bool _inQuote = false;

  _FuriganaBuilder({required this.quoteStyle});

  @override
  void visitElementBefore(md.Element element) {
    if (element.tag == _quoteTag) _inQuote = true;
  }

  @override
  Widget? visitElementAfterWithContext(
    BuildContext context,
    md.Element element,
    TextStyle? preferredStyle,
    TextStyle? parentStyle,
  ) {
    if (element.tag == _quoteTag) {
      _inQuote = false;
      return null;
    }
    final style = DefaultTextStyle.of(
      context,
    ).style.merge(_inQuote ? quoteStyle : parentStyle);
    // As text, so that it's joined to the text around it and wraps with it.
    return Text.rich(
      WidgetSpan(
        alignment: PlaceholderAlignment.baseline,
        baseline: TextBaseline.alphabetic,
        style: style,
        child: FuriganaText(
          word: element.textContent,
          reading: element.attributes[FuriganaSyntax.readingAttribute]!,
          style: style,
        ),
      ),
    );
  }
}

/// Draws a code block with its long lines wrapped.
///
/// `flutter_markdown_plus` lets them scroll sideways instead, which takes the
/// left and right swipes that rate a card on phones.
class _CodeBlockBuilder extends MarkdownElementBuilder {
  final MarkdownStyleSheet styleSheet;

  _CodeBlockBuilder(this.styleSheet);

  @override
  Widget visitText(md.Text text, TextStyle? preferredStyle) => Padding(
    padding: styleSheet.codeblockPadding ?? EdgeInsets.zero,
    child: Text(
      text.text.replaceFirst(RegExp(r'\n$'), ''),
      style: styleSheet.code,
    ),
  );
}
