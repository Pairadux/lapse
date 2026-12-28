import 'package:flutter_test/flutter_test.dart';
import 'package:lapse/features/cards/domain/japanese_markdown.dart';
import 'package:markdown/markdown.dart';

void main() {
  String html(String text) => markdownToHtml(
    text,
    inlineSyntaxes: [FuriganaSyntax(), JapaneseEmphasisSyntax()],
    extensionSet: ExtensionSet.gitHubFlavored,
  ).trim();

  String withReading(String word, String reading) =>
      '<furigana reading="$reading">$word</furigana>';

  final eat = withReading('食', 'た');
  final japan = withReading('日本', 'にほん');

  group('furigana', () {
    final cases = {
      '食[た]べる': '<p>$eatべる</p>',
      '毎日 日本[にほん]': '<p>毎日$japan</p>',
      '**食[た]べる**': '<p><strong>$eatべる</strong></p>',
      '- 食[た]べる': '<ul>\n<li>$eatべる</li>\n</ul>',
      '[食[た]べる](https://a.b)': '<p><a href="https://a.b">$eatべる</a></p>',
      '`食[た]べる`': '<p><code>食[た]べる</code></p>',
      r'食\[た]べる': '<p>食[た]べる</p>',
      '[日本](https://a.b)': '<p><a href="https://a.b">日本</a></p>',
      '日本[Japan]': '<p>日本[Japan]</p>',
    };
    cases.forEach((text, expected) {
      test(text, () => expect(html(text), expected));
    });
  });

  group('bold and italics next to Japanese', () {
    const cases = {
      '**「日本」**です': '<p><strong>「日本」</strong>です</p>',
      'これは**「日本」**です': '<p>これは<strong>「日本」</strong>です</p>',
      'これは**日本。**次': '<p>これは<strong>日本。</strong>次</p>',
      '**「あ」**と**「い」**': '<p><strong>「あ」</strong>と<strong>「い」</strong></p>',
      '*（注）*です': '<p><em>（注）</em>です</p>',
      '***「日本」***です': '<p><em><strong>「日本」</strong></em>です</p>',
      '日本**の**車': '<p>日本<strong>の</strong>車</p>',
      '**"to eat"**の意味': '<p><strong>&quot;to eat&quot;</strong>の意味</p>',
    };
    cases.forEach((text, expected) {
      test(text, () => expect(html(text), expected));
    });

    test('a space still stops asterisks from opening or closing', () {
      expect(html('日本 ** の ** 車'), '<p>日本 ** の ** 車</p>');
    });
  });

  test('text without Japanese parses as it does without these syntaxes', () {
    for (final text in [
      '**bold** and *italics*',
      'un*frigging*believable',
      '2 * 3 * 4',
      'a**"b"**c',
      '***both*** **a *b* c**',
      '**"quoted"** text',
      r'\*not\* a **list',
    ]) {
      expect(
        html(text),
        markdownToHtml(text, extensionSet: ExtensionSet.gitHubFlavored).trim(),
        reason: text,
      );
    }
  });
}
