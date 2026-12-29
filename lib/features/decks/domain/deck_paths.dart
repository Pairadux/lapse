import 'package:lapse/features/decks/domain/deck.dart';

/// Where each of [decks] sits in the tree, by deck ID: the names from the top
/// level down to the deck itself, as in `Spanish::Verbs`.
Map<String, String> deckPaths(List<Deck> decks, {String separator = '::'}) {
  final byId = {for (final deck in decks) deck.deckId: deck};
  final paths = <String, String>{};

  for (final deck in decks) {
    final segments = <String>[];
    var current = deck;
    while (true) {
      segments.add(current.deckName);
      final parent = byId[current.parentId];
      if (parent == null) break;
      current = parent;
    }
    paths[deck.deckId] = segments.reversed.join(separator);
  }
  return paths;
}
