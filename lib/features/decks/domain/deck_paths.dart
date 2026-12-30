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

/// [decks] from the top of the tree down, in alphabetical order: each deck
/// right before its sub-decks. The depth of a top-level deck is 0.
List<({Deck deck, String path, int depth})> deckTree(List<Deck> decks) {
  // Sorts before anything in a name, so that a deck's own come right after it.
  const separator = '\u0000';
  final keys = deckPaths(decks, separator: separator);
  final sorted = [...decks]
    ..sort((a, b) => keys[a.deckId]!.compareTo(keys[b.deckId]!));
  return [
    for (final deck in sorted)
      (
        deck: deck,
        path: keys[deck.deckId]!.replaceAll(separator, '::'),
        depth: separator.allMatches(keys[deck.deckId]!).length,
      ),
  ];
}

/// The IDs of the deck [deckId] and every deck inside it, at any depth.
Set<String> deckWithDescendants(String deckId, List<Deck> decks) {
  final byParent = <String, List<Deck>>{};
  for (final deck in decks) {
    if (deck.parentId case final parentId?) {
      byParent.putIfAbsent(parentId, () => []).add(deck);
    }
  }

  final found = {deckId};
  final queue = [deckId];
  while (queue.isNotEmpty) {
    for (final child in byParent[queue.removeLast()] ?? const <Deck>[]) {
      if (found.add(child.deckId)) queue.add(child.deckId);
    }
  }
  return found;
}
