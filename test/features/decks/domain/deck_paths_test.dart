import 'package:flutter_test/flutter_test.dart';
import 'package:lapse/features/decks/domain/deck.dart';
import 'package:lapse/features/decks/domain/deck_paths.dart';

void main() {
  Deck deck(String name, {String? parent}) => Deck(
    deckId: name,
    parentId: parent,
    deckName: name,
    createdAt: DateTime(2026),
    updatedAt: DateTime(2026),
  );

  test('a path runs from the top level down to the deck', () {
    final decks = [
      deck('Irregular', parent: 'Verbs'),
      deck('Verbs', parent: 'Spanish'),
      deck('Spanish'),
    ];

    expect(deckPaths(decks), {
      'Spanish': 'Spanish',
      'Verbs': 'Spanish::Verbs',
      'Irregular': 'Spanish::Verbs::Irregular',
    });
    expect(
      deckPaths(decks, separator: ' › ')['Irregular'],
      'Spanish › Verbs › Irregular',
    );
  });

  test('a deck whose parent is gone counts as top level', () {
    expect(deckPaths([deck('Verbs', parent: 'Spanish')]), {'Verbs': 'Verbs'});
  });

  test('decks inside each other still get a path', () {
    // Two devices can each move one of them into the other before they sync.
    final decks = [deck('A', parent: 'B'), deck('B', parent: 'A')];

    expect(deckPaths(decks), {'A': 'B::A', 'B': 'A::B'});
  });

  test('a tree lists each deck right before its sub-decks', () {
    // A space sorts before a colon, which would split Spanish from its own.
    final decks = [
      deck('Spanish food'),
      deck('Verbs', parent: 'Spanish'),
      deck('Biology'),
      deck('Spanish'),
    ];

    expect(
      [for (final entry in deckTree(decks)) (entry.path, entry.depth)],
      [
        ('Biology', 0),
        ('Spanish', 0),
        ('Spanish::Verbs', 1),
        ('Spanish food', 0),
      ],
    );
  });

  test('finds the decks inside a deck, also if they contain each other', () {
    final decks = [
      deck('Spanish'),
      deck('Verbs', parent: 'Spanish'),
      deck('Irregular', parent: 'Verbs'),
      deck('A', parent: 'B'),
      deck('B', parent: 'A'),
    ];

    expect(deckWithDescendants('Spanish', decks), {
      'Spanish',
      'Verbs',
      'Irregular',
    });
    expect(deckWithDescendants('Verbs', decks), {'Verbs', 'Irregular'});
    expect(deckWithDescendants('A', decks), {'A', 'B'});
  });
}
