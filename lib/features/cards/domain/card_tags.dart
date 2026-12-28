import 'dart:convert';

/// The rules for a card's tags: short labels for finding cards across decks.
///
/// Upper and lower case count as the same tag. A comma separates tags where
/// they're typed or exported together, so a tag can't contain one.
abstract final class CardTags {
  static const maxCount = 10;

  /// In UTF-16 code units, so that ten tags always fit the server's limit.
  static const maxLength = 30;

  /// Commas, including the ones Japanese keyboards type.
  static final _separator = RegExp('[,、，]');

  /// Whether [a] and [b] are the same tag.
  static bool isSame(String a, String b) => a.toLowerCase() == b.toLowerCase();

  /// The tags in [text], as typed or exported: `verb, n5`.
  static List<String> split(String text) => tidy(text.split(_separator));

  /// Whether [text] ends in a comma, which completes the tag before it.
  static bool endsTag(String text) =>
      text.isNotEmpty && _separator.hasMatch(text[text.length - 1]);

  /// [tags] as one line of text, for [split] to read back.
  static String join(List<String> tags) => tags.join(', ');

  /// [tags] with extra spaces, blanks and repeats removed. Of tags that differ
  /// only in case, the first is kept.
  static List<String> tidy(Iterable<String> tags) {
    final byKey = <String, String>{};
    for (final tag in tags) {
      final clean = tag.trim().replaceAll(RegExp(r'\s+'), ' ');
      if (clean.isNotEmpty) byKey.putIfAbsent(clean.toLowerCase(), () => clean);
    }
    return byKey.values.toList();
  }

  /// Why [tags], already tidied, can't be saved, or null if they can.
  static String? problemWith(List<String> tags) {
    if (tags.length > maxCount) return 'has more than $maxCount tags';
    for (final tag in tags) {
      if (tag.length > maxLength) {
        return 'tag "$tag" is longer than $maxLength characters';
      }
      if (tag.contains(_separator)) return 'tag "$tag" contains a comma';
    }
    return null;
  }

  /// The form stored in the database: a JSON list.
  static String encode(List<String> tags) => jsonEncode(tags);

  static List<String> decode(String stored) =>
      List.unmodifiable((jsonDecode(stored) as List<dynamic>).cast<String>());
}
