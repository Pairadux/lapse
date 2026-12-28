import 'dart:math';

import 'package:equatable/equatable.dart';
import 'package:lapse/features/decks/domain/deck.dart';

/// A deck paired with its aggregated card counts (including all descendant
/// decks). Cards that were never studied count as new, not as due.
class DeckWithCounts extends Equatable {
  final Deck deck;
  final int cardCount;
  final int dueCount;
  final int newCount;

  const DeckWithCounts({
    required this.deck,
    required this.cardCount,
    required this.dueCount,
    required this.newCount,
  });

  /// The same deck with at most [max] new cards.
  DeckWithCounts limitNew(int max) => DeckWithCounts(
    deck: deck,
    cardCount: cardCount,
    dueCount: dueCount,
    newCount: min(newCount, max),
  );

  @override
  List<Object?> get props => [deck, cardCount, dueCount, newCount];
}
