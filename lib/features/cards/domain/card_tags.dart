import 'dart:convert';

/// The rules for a card's tags: short labels for finding cards across decks.
///
/// A tag can sit inside a broader one, separated by a slash:
/// `japanese/people/family` is also found under `japanese/people` and
/// `japanese`. The whole path is stored as one tag.
///
/// Upper and lower case count as the same tag. A comma separates tags where
/// they're typed or exported together, so a tag can't contain one.
abstract final class CardTags {
  static const maxCount = 10;

  /// For the whole path, in UTF-16 code units, so that ten tags fit the
  /// server's limit.
  static const maxLength = 60;

  /// Commas, including the ones Japanese keyboards type.
  static final _separator = RegExp('[,、，]');

  /// Slashes, including the one Japanese keyboards type.
  static final _levelSeparator = RegExp('[/／]');

  /// Whether [a] and [b] are the same tag.
  static bool isSame(String a, String b) => a.toLowerCase() == b.toLowerCase();

  /// Whether [tag] is [other] or sits somewhere inside it.
  static bool isWithin(String tag, String other) =>
      '${tag.toLowerCase()}/'.startsWith('${other.toLowerCase()}/');

  /// The tag [tag] sits directly inside, or null at the top level.
  static String? parentOf(String tag) {
    final slash = tag.lastIndexOf('/');
    return slash == -1 ? null : tag.substring(0, slash);
  }

  /// [tags] and every tag they sit inside, each once, in alphabetical order
  /// with a tag's own right after it.
  static List<String> tree(Iterable<String> tags) {
    // Slashes sort first, so that `a/b` comes before `a b`.
    String key(String tag) => tag.toLowerCase().replaceAll('/', '\u0000');
    return tidy([
      for (final tag in tags)
        for (String? t = tag; t != null; t = parentOf(t)) t,
    ])..sort((a, b) => key(a).compareTo(key(b)));
  }

  /// The tags in [text], as typed or exported: `verb, n5`.
  static List<String> split(String text) => tidy(text.split(_separator));

  /// Whether [text] ends in a comma, which completes the tag before it.
  static bool endsTag(String text) =>
      text.isNotEmpty && _separator.hasMatch(text[text.length - 1]);

  /// [tags] as one line of text, for [split] to read back.
  static String join(List<String> tags) => tags.join(', ');

  /// [tags] with extra spaces and slashes, blanks and repeats removed. Of tags
  /// that differ only in case, the first is kept.
  static List<String> tidy(Iterable<String> tags) {
    final byKey = <String, String>{};
    for (final tag in tags) {
      final clean = tag
          .split(_levelSeparator)
          .map((level) => level.trim().replaceAll(RegExp(r'\s+'), ' '))
          .where((level) => level.isNotEmpty)
          .join('/');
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
