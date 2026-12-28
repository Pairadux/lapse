import 'package:material_ui/material_ui.dart';

/// A word with its reading in small kana above it.
///
/// Meant for a [WidgetSpan] aligned to the baseline, which scales it with the
/// text around it, so it does no scaling of its own.
class FuriganaText extends StatelessWidget {
  /// The reading's size next to the word's, as is usual in print.
  static const _readingScale = 0.5;

  final String word;
  final String reading;
  final TextStyle style;

  const FuriganaText({
    super.key,
    required this.word,
    required this.reading,
    required this.style,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      // From the bottom up, because a column's baseline is its first child's,
      // and the word is what lines up with the text around it.
      verticalDirection: VerticalDirection.up,
      children: [
        Text(
          word,
          style: style,
          textAlign: TextAlign.center,
          textScaler: TextScaler.noScaling,
        ),
        // Screen readers would say the word twice.
        ExcludeSemantics(
          child: Text(
            reading,
            style: style.copyWith(
              fontSize: style.fontSize! * _readingScale,
              height: 1,
            ),
            textAlign: TextAlign.center,
            textScaler: TextScaler.noScaling,
          ),
        ),
      ],
    );
  }
}
