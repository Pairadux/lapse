import 'package:lapse/features/cards/domain/furigana.dart';
import 'package:markdown/markdown.dart';

/// Reads `食[た]` as a [tag] element holding the word, with the reading in its
/// [readingAttribute].
class FuriganaSyntax extends InlineSyntax {
  static const tag = 'furigana';
  static const readingAttribute = 'reading';

  FuriganaSyntax() : super(furiganaPattern);

  @override
  bool onMatch(InlineParser parser, Match match) {
    parser.addNode(
      Element.text(tag, match[1]!)..attributes[readingAttribute] = match[2]!,
    );
    return true;
  }
}

/// `*emphasis*` and `**strong**` that also work in Japanese.
///
/// Markdown decides whether asterisks open or close by the spaces and
/// punctuation around them. Japanese has no spaces between words, so
/// `**「日本」**です` would show its asterisks. Next to Japanese text, asterisks
/// here open unless a space follows them, and close unless one comes before.
class JapaneseEmphasisSyntax extends EmphasisSyntax {
  static final _japanese = RegExp('[$japaneseCharacters]');

  JapaneseEmphasisSyntax() : super.asterisk();

  @override
  bool onMatch(InlineParser parser, Match match) {
    final source = parser.source;
    final start = parser.pos;
    final end = start + match[0]!.length;
    // The edges of the text count as spaces.
    final before = start == 0 ? ' ' : source[start - 1];
    final after = end == source.length ? ' ' : source[end];
    if (!_japanese.hasMatch(before) && !_japanese.hasMatch(after)) {
      return super.onMatch(parser, match);
    }

    final node = Text(match[0]!);
    parser.pushDelimiter(
      _JapaneseDelimiterRun(
        node: node,
        char: parser.charAt(start),
        syntax: this,
        tags: tags!,
        canOpen: !DelimiterRun.unicodeWhitespace.contains(after),
        canClose: !DelimiterRun.unicodeWhitespace.contains(before),
      ),
    );
    parser.addNode(node);
    return true;
  }
}

/// A [DelimiterRun] whose [canOpen] and [canClose] are given rather than
/// worked out, which its own constructor doesn't allow.
class _JapaneseDelimiterRun implements DelimiterRun {
  @override
  Text node;
  @override
  bool isActive = true;
  @override
  final int char;
  @override
  final DelimiterSyntax syntax;
  @override
  final List<DelimiterTag> tags;
  @override
  final bool canOpen;
  @override
  final bool canClose;

  _JapaneseDelimiterRun({
    required this.node,
    required this.char,
    required this.syntax,
    required this.tags,
    required this.canOpen,
    required this.canClose,
  });

  @override
  int get length => node.text.length;

  @override
  bool get allowIntraWord => syntax.allowIntraWord;
}
