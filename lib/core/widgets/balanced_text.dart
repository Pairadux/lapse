import 'package:flutter/widgets.dart';

/// Centered text whose lines are about equally long, so that no word is left
/// alone on the last one. What `text-wrap: balance` does on the web.
class BalancedText extends StatelessWidget {
  final String text;
  final TextStyle? style;

  const BalancedText(this.text, {super.key, this.style});

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => SizedBox(
      width: _narrowestWidth(context, constraints.maxWidth),
      child: Text(text, style: style, textAlign: TextAlign.center),
    ),
  );

  /// The narrowest the text can be without taking more lines than it does at
  /// [maxWidth].
  double _narrowestWidth(BuildContext context, double maxWidth) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: DefaultTextStyle.of(context).style.merge(style),
      ),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    );
    int linesAt(double width) {
      painter.layout(maxWidth: width);
      return painter.computeLineMetrics().length;
    }

    final lines = linesAt(maxWidth);
    // No line can be narrower than the longest word.
    var tooNarrow = painter.minIntrinsicWidth - 1;
    var fits = maxWidth;
    while (lines > 1 && fits - tooNarrow > 1) {
      final middle = (tooNarrow + fits) / 2;
      if (linesAt(middle) > lines) {
        tooNarrow = middle;
      } else {
        fits = middle;
      }
    }
    painter.dispose();
    return fits;
  }
}
