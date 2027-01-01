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

  /// All cards that were never studied: [newCount] without a limit.
  final int unstartedCount;

  /// When the first of the started cards is due, or null if there are none.
  final DateTime? nextDue;

  const DeckWithCounts({
    required this.deck,
    required this.cardCount,
    required this.dueCount,
    required this.newCount,
    int? unstartedCount,
    this.nextDue,
  }) : unstartedCount = unstartedCount ?? newCount;

  int get startedCount => cardCount - unstartedCount;

  /// The share of the started cards that are due, from 0 to 1, or null if none
  /// were started.
  double? get fadedShare => startedCount == 0 ? null : dueCount / startedCount;

  /// The same deck with at most [max] new cards.
  DeckWithCounts limitNew(int max) => DeckWithCounts(
    deck: deck,
    cardCount: cardCount,
    dueCount: dueCount,
    newCount: min(newCount, max),
    unstartedCount: unstartedCount,
    nextDue: nextDue,
  );

  @override
  List<Object?> get props => [
    deck,
    cardCount,
    dueCount,
    newCount,
    unstartedCount,
    nextDue,
  ];
}
