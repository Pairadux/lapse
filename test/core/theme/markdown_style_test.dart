import 'dart:math' as math;

import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lapse/core/theme/app_theme.dart';
import 'package:lapse/features/cards/presentation/widgets/card_markdown.dart';
import 'package:lapse/core/theme/markdown_style.dart';
import 'package:lapse/features/study/presentation/widgets/card_side.dart';
import 'package:material_ui/material_ui.dart';

/// The WCAG contrast ratio, from 1 (the same) to 21 (black on white).
double _contrast(Color a, Color b) {
  final lums = [a.computeLuminance(), b.computeLuminance()];
  return (lums.reduce(math.max) + 0.05) / (lums.reduce(math.min) + 0.05);
}

void main() {
  /// Pumps [child] with the app's theme, as `main.dart` passes it on to the
  /// Markdown package, and returns the style sheet its card text uses.
  Future<MarkdownStyleSheet> styleSheetOf(
    WidgetTester tester,
    Widget child,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        // ignore: deprecated_member_use
        builder: (_, page) => MaterialUiCompatibilityBridge(child: page!),
        home: Material(child: child),
      ),
    );
    return tester.widget<CardMarkdown>(find.byType(CardMarkdown)).styleSheet;
  }

  void expectReadableQuotes(MarkdownStyleSheet sheet) {
    final box = (sheet.blockquoteDecoration! as BoxDecoration).color!;
    // 4.5 is the WCAG minimum for normal text.
    expect(_contrast(sheet.blockquote!.color!, box), greaterThan(4.5));
  }

  testWidgets('quotes are readable on the study card', (tester) async {
    expectReadableQuotes(
      await styleSheetOf(
        tester,
        const CardSide(text: '> quote', textSize: CardTextSize.desktop),
      ),
    );
  });

  testWidgets('quotes are readable in the default card text style', (
    tester,
  ) async {
    expectReadableQuotes(
      await styleSheetOf(
        tester,
        Builder(
          builder: (context) => CardMarkdown(
            text: '> quote',
            styleSheet: appMarkdownStyleSheet(context),
          ),
        ),
      ),
    );
  });
}
