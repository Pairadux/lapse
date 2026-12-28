import 'package:flutter_test/flutter_test.dart';
import 'package:lapse/features/decks/domain/deck.dart';
import 'package:lapse/features/decks/domain/deck_with_counts.dart';
import 'package:lapse/features/decks/presentation/providers/deck_list_state.dart';

void main() {
  DeckWithCounts deck({int due = 0, int unstarted = 0}) => DeckWithCounts(
    deck: Deck.create(deckName: 'Deck'),
    cardCount: 100,
    dueCount: due,
    newCount: unstarted,
  );

  test('the limit applies to each deck, and to all of them together', () {
    final list = DeckListState([
      deck(due: 3, unstarted: 15),
      deck(due: 4, unstarted: 300),
    ], newLeft: 20);

    expect(list.decks.map((deck) => deck.newCount), [15, 20]);
    expect(list.totalNewCount, 20);
    expect(list.totalDueCount, 7);
    expect(list.totalCardCount, 200);
  });

  test('counts every new card while under the limit', () {
    final list = DeckListState([
      deck(unstarted: 2),
      deck(unstarted: 3),
    ], newLeft: 20);

    expect(list.totalNewCount, 5);
  });
}
