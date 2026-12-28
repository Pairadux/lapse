import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lapse/features/cards/data/card_repository_provider.dart';
import 'package:lapse/features/cards/domain/card_tags.dart';
import 'package:lapse/features/cards/domain/flashcard.dart';
import 'package:lapse/features/cards/domain/furigana.dart';
import 'package:lapse/features/cards/presentation/models/card_browser_filters.dart';
import 'package:lapse/features/decks/data/deck_repository_provider.dart';

/// Returns all cards matching the given filters, sorted.
///
/// Dropped when the screen closes, so it reloads each time it's opened.
final filteredCardsProvider = FutureProvider.autoDispose
    .family<List<Flashcard>, CardBrowserFilters>((ref, filters) async {
      final cardRepo = ref.watch(cardRepositoryProvider);

      // Fetch cards: filter by deck (including nested children) or all
      final List<Flashcard> allCards;
      if (filters.selectedDeckId != null) {
        final deckRepo = ref.watch(deckRepositoryProvider);
        final deckIds = await deckRepo.getDescendantIds(
          filters.selectedDeckId!,
        );
        allCards = await cardRepo.getByDeckIds(deckIds);
      } else {
        allCards = await cardRepo.getAllCards();
      }

      // Apply text filter (front/back search)
      var filtered = allCards;
      if (filters.searchQuery.isNotEmpty) {
        String searchable(String text) => withoutFurigana(text).toLowerCase();
        final query = searchable(filters.searchQuery);
        filtered = filtered
            .where(
              (card) =>
                  searchable(card.front).contains(query) ||
                  searchable(card.back).contains(query),
            )
            .toList();
      }

      // Apply card state filter
      if (filters.cardState != CardStateFilter.all) {
        filtered = filtered
            .where((card) => _mapCardState(card.cardState) == filters.cardState)
            .toList();
      }

      // Apply tag filter
      if (filters.tags.isNotEmpty) {
        filtered = filtered
            .where(
              (card) => filters.tags.every(
                (wanted) =>
                    card.tags.any((tag) => CardTags.isWithin(tag, wanted)),
              ),
            )
            .toList();
      }

      // Apply sorting
      filtered.sort((a, b) {
        int compare;
        switch (filters.sortBy) {
          case CardSortBy.dueDate:
            compare = a.dueDate.compareTo(b.dueDate);
          case CardSortBy.difficulty:
            compare = a.difficulty.compareTo(b.difficulty);
          case CardSortBy.created:
            compare = a.createdAt.compareTo(b.createdAt);
          case CardSortBy.reviewed:
            final aRev = a.lastReview ?? DateTime(1970);
            final bRev = b.lastReview ?? DateTime(1970);
            compare = aRev.compareTo(bRev);
          case CardSortBy.stability:
            compare = a.stability.compareTo(b.stability);
        }
        return filters.sortAscending ? compare : -compare;
      });

      return filtered;
    });

/// Maps domain CardState to the filter enum.
CardStateFilter _mapCardState(CardState state) {
  switch (state) {
    case CardState.newCard:
      return CardStateFilter.newCard;
    case CardState.learning:
      return CardStateFilter.learning;
    case CardState.review:
      return CardStateFilter.review;
    case CardState.relearning:
      return CardStateFilter.relearning;
  }
}
