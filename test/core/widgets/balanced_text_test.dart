import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lapse/core/widgets/balanced_text.dart';

void main() {
  /// The text in lines, in a box [width] wide. Each letter is 10 wide.
  Future<List<String>> linesOf(
    WidgetTester tester,
    String text, {
    required double width,
  }) async {
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Center(
          child: SizedBox(
            width: width,
            child: Align(
              child: BalancedText(text, style: const TextStyle(fontSize: 10)),
            ),
          ),
        ),
      ),
    );
    final paragraph = tester.renderObject<RenderParagraph>(
      find.byType(RichText),
    );
    final lines = <String>[];
    for (var start = 0; start < text.length;) {
      final line = paragraph.getPositionForOffset(
        Offset(paragraph.size.width, lines.length * 10 + 5),
      );
      lines.add(text.substring(start, line.offset).trim());
      start = line.offset + 1;
    }
    return lines;
  }

  testWidgets('leaves no word alone on the last line', (tester) async {
    const text = 'aaaa bbbb cccc dddd';
    expect(await linesOf(tester, text, width: 200), [text]);
    expect(await linesOf(tester, text, width: 150), ['aaaa bbbb', 'cccc dddd']);
  });

  testWidgets('a word too long for a line still shows', (tester) async {
    await linesOf(tester, 'a bbbbbbbbbbbbbbbbbbbb', width: 100);
    expect(tester.takeException(), isNull);
  });
}
