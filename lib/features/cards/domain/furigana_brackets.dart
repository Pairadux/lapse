import 'package:lapse/features/cards/domain/furigana.dart';

/// The brackets that mark a reading while typing, besides `[ ]`, which always
/// work but are hard to reach on a Japanese keyboard.
///
/// Whatever is typed, `[ ]` is what's saved, so nothing else has to know about
/// this.
enum FuriganaBrackets {
  /// Half-width ones count too: they look alike, and keyboards differ in which
  /// they give.
  round('[（(]', '[）)]', label: '（ ）', example: '食（た）べる'),
  corner('「', '」', label: '「 」', example: '食「た」べる'),
  square(r'\[', r'\]', label: '[ ] only', example: '食[た]べる');

  /// Regular expressions for each bracket.
  final String _open;
  final String _close;

  final String label;

  /// How to type た above 食.
  final String example;

  const FuriganaBrackets(
    this._open,
    this._close, {
    required this.label,
    required this.example,
  });

  /// [text] with the readings typed in these brackets in `[ ]` instead.
  ///
  /// These brackets are ordinary punctuation too, so only a pair that holds
  /// nothing but kana, straight after kanji, counts as a reading.
  String toStored(String text) => text.replaceAllMapped(
    readingBetween(_open, _close),
    (match) => '${match[1]}[${match[2]}]',
  );
}
