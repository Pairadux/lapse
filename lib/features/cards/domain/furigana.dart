/// Furigana (kana readings above kanji) in card text.
///
/// A reading is stored as Anki writes it: in square brackets, straight after
/// its kanji, as in `食[た]べる`. Only kana counts as a reading, and only after
/// kanji or digits, so other brackets and Markdown links are left alone.
///
/// The word being read is all the kanji before the bracket. A space marks
/// where it starts when more kanji come right before it, as in
/// `毎日 日本語[にほんご]`, and isn't shown.
library;

/// A kanji, a mark that stands in for one (々〆〇ヵヶ), or a digit, which is
/// read together with its counter: `1人[ひとり]`.
const _baseCharacter =
    '(?:[0-9０-９々〆〇ヵヶ\u3400-\u4DBF\u4E00-\u9FFF\uF900-\uFAFF]'
    '|[\uD840-\uD8BF][\uDC00-\uDFFF])';

/// All the kanji in a row. It only starts at the first, so that long runs
/// without a reading aren't tried again from each kanji.
const _base = '(?<!$_baseCharacter)($_baseCharacter+)';

/// Hiragana and katakana, with ー and ・.
const _kana = '[\u3041-\u30FF]+';

/// Japanese text of any kind, punctuation included, as the inside of a regular
/// expression's character class.
const japaneseCharacters =
    '\u3001-\u9FFF\uF900-\uFAFF\uFF01-\uFFEF\uD840-\uD8BF\uDC00-\uDFFF';

/// Follows Japanese text or another reading, so a space between an English
/// word and a kanji is still shown.
const _afterJapanese = '(?<=[$japaneseCharacters]|$_kana\\])';

/// A word with its reading. Group 1 is the word, group 2 the reading.
const furiganaPattern = '(?:$_afterJapanese )?$_base\\[($_kana)\\]';

final _furigana = RegExp(furiganaPattern);

/// A word with its reading between brackets that match the expressions [open]
/// and [close], in the same groups as [furiganaPattern].
RegExp readingBetween(String open, String close) =>
    RegExp('$_base$open($_kana)$close');

final _reading = RegExp('^$_kana\$');

/// Whether [text] could be a word's reading: nothing but kana.
bool isReading(String text) => _reading.hasMatch(text);

/// [text] as it reads without its furigana: `食[た]べる` becomes `食べる`.
///
/// Anything that lists, searches or compares card text goes through this.
String withoutFurigana(String text) => text.contains('[')
    ? text.replaceAllMapped(_furigana, (match) => match[1]!)
    : text;

/// The lines of [text] that have furigana, or null if there are none.
///
/// A question often asks in English about a line of Japanese; this leaves out
/// the English.
String? linesWithFurigana(String text) {
  final lines = text.split('\n').where(_furigana.hasMatch);
  return lines.isEmpty ? null : lines.join('\n');
}

/// Whether [a] and [b] are the same text, ignoring furigana that only one of
/// them has.
///
/// With readings on both, those must match too: 辛[から]い (spicy) and
/// 辛[つら]い (painful) are different words.
bool isSameCardText(String a, String b) {
  if (a == b) return true;
  final plainA = withoutFurigana(a);
  final plainB = withoutFurigana(b);
  return plainA == plainB && (plainA == a || plainB == b);
}
