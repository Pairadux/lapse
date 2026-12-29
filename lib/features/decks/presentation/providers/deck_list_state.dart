import 'dart:math';

import 'package:equatable/equatable.dart';
import 'package:lapse/features/decks/domain/deck_with_counts.dart';

/// The top-level decks, and totals over all decks.
class DeckListState extends Equatable {
  /// Each deck's new cards are what it would give on its own, so together they
  /// can come to more than [totalNewCount].
  final List<DeckWithCounts> decks;
  final int totalCardCount;
  final int totalDueCount;
  final int totalNewCount;
  final int totalUnstartedCount;

  const DeckListState._({
    required this.decks,
    required this.totalCardCount,
    required this.totalDueCount,
    required this.totalNewCount,
    required this.totalUnstartedCount,
  });

  /// [decks] with their full counts, of which [newLeft] new cards can still be
  /// started today.
  factory DeckListState(List<DeckWithCounts> decks, {required int newLeft}) {
    int total(int Function(DeckWithCounts deck) count) =>
        decks.fold(0, (sum, deck) => sum + count(deck));
    return DeckListState._(
      decks: [for (final deck in decks) deck.limitNew(newLeft)],
      totalCardCount: total((deck) => deck.cardCount),
      totalDueCount: total((deck) => deck.dueCount),
      totalNewCount: min(total((deck) => deck.newCount), newLeft),
      totalUnstartedCount: total((deck) => deck.unstartedCount),
    );
  }

  @override
  List<Object?> get props => [
    decks,
    totalCardCount,
    totalDueCount,
    totalNewCount,
    totalUnstartedCount,
  ];
}
