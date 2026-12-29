import 'package:lapse/features/decks/domain/deck.dart';

/// Where each of [decks] sits in the tree, by deck ID: the names from the top
/// level down to the deck itself, as in `Spanish::Verbs`.
///
/// Two devices can each move one deck into the other before they sync, which
/// leaves both inside each other. Their paths stop where they would repeat.
Map<String, String> deckPaths(List<Deck> decks, {String separator = '::'}) {
  final byId = {for (final deck in decks) deck.deckId: deck};
  final paths = <String, String>{};

  for (final deck in decks) {
    final segments = <String>[];
    final seen = <String>{};
    Deck? current = deck;
    while (current != null && seen.add(current.deckId)) {
      segments.add(current.deckName);
      current = byId[current.parentId];
    }
    paths[deck.deckId] = segments.reversed.join(separator);
  }
  return paths;
}
