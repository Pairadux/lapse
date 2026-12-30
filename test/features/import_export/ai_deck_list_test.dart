import 'package:flutter_test/flutter_test.dart';
import 'package:lapse/features/cards/domain/flashcard.dart';
import 'package:lapse/features/decks/domain/deck.dart';
import 'package:lapse/features/import_export/domain/ai_deck_list.dart';

void main() {
  Deck deck(String name, {String? parent}) => Deck(
    deckId: name,
    parentId: parent,
    deckName: name,
    createdAt: DateTime(2026),
    updatedAt: DateTime(2026),
  );

  final decks = [
    deck('Words', parent: 'Japanese'),
    deck('Japanese'),
    deck('Biology'),
  ];

  /// The card made on day [day].
  Flashcard card(
    String deckId,
    String front,
    String back, {
    int day = 1,
    List<String> tags = const [],
  }) => Flashcard.fromMap({
    ...Flashcard.newCard(
      deckId: deckId,
      front: front,
      back: back,
      tags: tags,
    ).toMap(),
    'created_at': DateTime.utc(2026, 1, day).toIso8601String(),
  });

  test('lists full deck paths, empty decks, tags and both sides', () {
    final list = AiDeckList(
      decks: decks,
      deckIds: {'Japanese', 'Words'},
      cards: [
        card('Words', '食[た]べる', 'to eat', day: 2, tags: ['verb', 'n5']),
        card('Words', 'これ', 'this\n\n*near me*', tags: ['N5']),
        card('Biology', 'cell', 'the unit of life', tags: ['exam']),
      ],
      maxTokens: AiListLength.short.maxTokens,
    );

    expect(list.text, '''
These decks and cards are already in Lapse.
- Write deck paths in full, exactly as they are here. Add a new deck only if none of these fits.
- Don't write cards that repeat these.

Tags in use: n5, verb

## Japanese (0 cards)

## Japanese::Words (2 cards)
- これ → this / *near me*
- 食[た]べる → to eat''');
    expect((list.cardCount, list.listedCount, list.hasBacks), (2, 2, true));
  });

  group('a list that is too long', () {
    // Each card is about 3 tokens of front and 25 of back.
    final cards = [
      for (var i = 1; i <= 20; i++)
        card('Words', 'front $i.', 'b' * 100, day: i, tags: ['verb']),
      card('Biology', 'old', 'b' * 100, day: 1),
    ];
    AiDeckList build(int maxTokens) => AiDeckList(
      decks: decks,
      deckIds: {'Japanese', 'Words', 'Biology'},
      cards: cards,
      maxTokens: maxTokens,
    );

    test('first loses its backs and tags, and says so', () {
      final list = build(300);

      expect((list.listedCount, list.hasBacks), (21, false));
      expect(list.text, contains('it has only the fronts.'));
      expect(list.text, contains('- front 1.\n- front 2.'));
      expect(list.text, isNot(contains('bbb')));
      expect(list.text, isNot(contains('Tags in use')));
    });

    test('then its oldest cards, and still names every deck', () {
      final list = build(120);

      expect(list.hasBacks, isFalse);
      expect(list.listedCount, inExclusiveRange(0, 21));
      final listed = list.listedCount;
      expect(list.text, contains('only the newest $listed of 21 cards.'));
      expect(list.text, contains('## Biology (1 card, 0 listed)'));
      expect(
        list.text,
        contains('## Japanese::Words (20 cards, $listed listed)'),
      );
      expect(list.text, contains('- front 20.'));
      expect(list.text, isNot(contains('- front 1.')));
    });

    test('stays within the limit, counting Japanese as longer', () {
      AiDeckList full(String character) => AiDeckList(
        decks: decks,
        deckIds: {'Words'},
        cards: [
          for (var i = 0; i < 3000; i++)
            card('Words', character * 20, character * 20),
        ],
        maxTokens: 6000,
      );
      final english = full('a');
      final japanese = full('食');

      for (final list in [english, japanese]) {
        expect(list.tokens, inInclusiveRange(5900, 6010));
      }
      expect(japanese.listedCount, greaterThan(200));
      expect(english.listedCount, greaterThan(japanese.listedCount * 3));
    });
  });
}
