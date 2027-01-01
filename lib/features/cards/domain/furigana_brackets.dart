import 'package:lapse/features/cards/domain/furigana.dart';

/// The brackets that mark a reading while typing, besides `[ ]`, which always
/// work but are hard to reach on a Japanese keyboard.
///
/// Whatever is typed, `[ ]` is what's saved, so nothing else has to know about
/// this.
enum FuriganaBrackets {
  /// Half-width ones count too: they look alike, and keyboards differ in which
  /// they give.
  round('[（(]', '[）)]', typed: ('（', '）'), label: '（ ）'),
  corner('「', '」', typed: ('「', '」'), label: '「 」'),
  square(r'\[', r'\]', typed: ('[', ']'), label: '[ ] only');

  /// Regular expressions for each bracket.
  final String _open;
  final String _close;

  /// The opening and the closing bracket that a button types.
  final (String, String) typed;
  final String label;

  const FuriganaBrackets(
    this._open,
    this._close, {
    required this.typed,
    required this.label,
  });

  /// How to type た above 食.
  String get example => '食${typed.$1}た${typed.$2}べる';

  /// [text] with the readings typed in these brackets in `[ ]` instead.
  ///
  /// These brackets are ordinary punctuation too, so only a pair that holds
  /// nothing but kana, straight after kanji, counts as a reading.
  String toStored(String text) => text.replaceAllMapped(
    readingBetween(_open, _close),
    (match) => '${match[1]}[${match[2]}]',
  );
}
