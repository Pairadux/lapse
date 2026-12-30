import 'package:flutter/rendering.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lapse/features/cards/presentation/widgets/card_markdown.dart';
import 'package:material_ui/material_ui.dart';

const _normal = TextStyle(fontSize: 20, color: Color(0xFF111111));
const _quote = TextStyle(fontSize: 20, color: Color(0xFF999999));

void main() {
  Future<void> pump(
    WidgetTester tester,
    String text, {
    double textScale = 1,
    double width = 400,
    WrapAlignment textAlign = WrapAlignment.start,
  }) => tester.pumpWidget(
    MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
        child: Material(
          child: Center(
            child: SizedBox(
              width: width,
              child: CardMarkdown(
                text: text,
                styleSheet: MarkdownStyleSheet(
                  p: _normal,
                  textAlign: textAlign,
                  strong: const TextStyle(fontWeight: FontWeight.bold),
                  blockquote: _quote,
                  blockquoteDecoration: const BoxDecoration(),
                  blockquotePadding: EdgeInsets.zero,
                  listBullet: _normal,
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );

  TextStyle styleOf(WidgetTester tester, String text) =>
      tester.widget<Text>(find.text(text)).style!;

  testWidgets('centered text has every paragraph in the middle', (
    tester,
  ) async {
    const text = 'は\n\nA longer line\n\n- one\n- item two';
    double middle(String text) =>
        tester.getRect(find.text(text, findRichText: true)).center.dx;
    double left(String text) =>
        tester.getRect(find.text(text, findRichText: true)).left;

    await pump(tester, text, textAlign: WrapAlignment.center);
    expect(middle('は'), moreOrLessEquals(middle('A longer line')));
    expect(left('one'), left('item two'), reason: 'a list stays lined up');

    await pump(tester, text);
    expect(left('は'), left('A longer line'));
  });

  testWidgets('puts the reading above its kanji, at half the size', (
    tester,
  ) async {
    await pump(tester, '食[た]べる');

    final word = tester.getRect(find.text('食'));
    final reading = tester.getRect(find.text('た'));
    expect(reading.bottom, lessThanOrEqualTo(word.top));
    expect(reading.center.dx, moreOrLessEquals(word.center.dx));
    expect(styleOf(tester, '食').fontSize, 20);
    expect(styleOf(tester, 'た').fontSize, 10);
  });

  testWidgets('the kanji stays on the line of the text around it', (
    tester,
  ) async {
    await pump(tester, '食[た]べる');

    // The paragraph's own baseline is that of its text, "べる".
    final paragraph = tester.renderObject<RenderParagraph>(
      find.byWidgetPredicate(
        (w) => w is RichText && w.text.toPlainText().contains('べる'),
      ),
    );
    final word = tester.renderObject<RenderParagraph>(
      find.descendant(of: find.text('食'), matching: find.byType(RichText)),
    );
    double baseline(RenderParagraph p) => p
        .localToGlobal(
          Offset(0, p.getDryBaseline(p.constraints, TextBaseline.alphabetic)!),
        )
        .dy;
    expect(baseline(word), moreOrLessEquals(baseline(paragraph)));
  });

  testWidgets('grows with the device text size once, not twice', (
    tester,
  ) async {
    await pump(tester, '食[た]べる');
    final normal = tester.getSize(find.byType(CardMarkdown)).height;
    final word = tester.getRect(find.text('食')).height;

    await pump(tester, '食[た]べる', textScale: 2);

    expect(
      tester.getSize(find.byType(CardMarkdown)).height,
      moreOrLessEquals(normal * 2, epsilon: 1),
    );
    expect(
      tester.getRect(find.text('食')).height,
      moreOrLessEquals(word * 2, epsilon: 1),
    );
  });

  testWidgets('follows the style of the text around it', (tester) async {
    await pump(tester, '食[た]\n\n**飲[の]**\n\n> 見[み]\n\n聞[き]');

    expect(styleOf(tester, '食').color, _normal.color);
    expect(styleOf(tester, '飲').fontWeight, FontWeight.bold);
    expect(styleOf(tester, '見').color, _quote.color);
    expect(styleOf(tester, '聞').color, _normal.color);
  });

  testWidgets('long text with furigana wraps', (tester) async {
    await pump(tester, '日本[にほん]と' * 12, width: 200);

    expect(tester.takeException(), isNull);
    final words = find.text('日本');
    expect(words, findsNWidgets(12));
    expect(
      tester.getRect(words.last).top,
      greaterThan(tester.getRect(words.first).bottom),
    );
    for (final word in words.evaluate()) {
      final right = tester.getRect(find.byWidget(word.widget)).right;
      expect(right, lessThanOrEqualTo(500));
    }
  });

  testWidgets('long lines in a code block wrap', (tester) async {
    const line = 'final total = items.map((item) => item.price).sum();';
    await pump(tester, '```\nshort\n$line\n```', width: 200);

    expect(find.byType(Scrollable), findsNothing);
    final code = tester.renderObject<RenderParagraph>(
      find.text('short\n$line', findRichText: true),
    );
    expect(code.size.width, lessThanOrEqualTo(200));
    expect(code.didExceedMaxLines, isFalse);
    expect(
      code.size.height,
      greaterThan(
        2 * code.getFullHeightForCaret(const TextPosition(offset: 0)),
      ),
    );
  });
}
