import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lapse/core/sync/sync_service.dart';
import 'package:lapse/core/utils/refresh_on_resume.dart';
import 'package:lapse/features/cards/data/card_repository_provider.dart';
import 'package:lapse/features/decks/data/deck_repository_provider.dart';
import 'package:lapse/features/decks/domain/deck.dart';
import 'package:lapse/features/decks/presentation/providers/deck_detail_state.dart';
import 'package:lapse/features/decks/presentation/providers/deck_list_provider.dart';
import 'package:lapse/features/study/presentation/providers/new_card_limit_provider.dart';

const int _cardPageSize = 50;

/// Dropped when the deck's page closes, so it reloads each time it's opened.
final deckDetailProvider = AsyncNotifierProvider.autoDispose
    .family<DeckDetailNotifier, DeckDetailState, String>(
      (arg) => DeckDetailNotifier(arg),
    );

class DeckDetailNotifier extends AsyncNotifier<DeckDetailState> {
  DeckDetailNotifier(this.deckId);
  final String deckId;

  @override
  Future<DeckDetailState> build() async {
    // Rebuild when a sync cycle completes so remote changes appear.
    // Local changes are already handled by invalidateSelf() and didPopNext().
    ref.watch(syncServiceProvider.select((s) => s.lastSyncTime));
    refreshOnResume(ref);

    // A reload keeps every page loaded so far, so a long list doesn't jump.
    final cardLimit = max(_cardPageSize, state.value?.cards.length ?? 0);

    final deckRepo = ref.watch(deckRepositoryProvider);
    final cardRepo = ref.watch(cardRepositoryProvider);
    final allowance = ref.watch(newCardAllowanceProvider);

    final (deck, ancestors, children, cards, counts, newLeft) = await (
      deckRepo.getById(deckId),
      deckRepo.getAncestors(deckId),
      deckRepo.getDecksWithCounts(parentId: deckId),
      cardRepo.getByDeckId(deckId, limit: cardLimit, offset: 0),
      deckRepo.getAggregatedCounts(deckId),
      allowance.leftToday(),
    ).wait;

    if (deck == null) throw DeckNotFoundException(deckId);

    return DeckDetailState(
      deck: deck,
      ancestors: ancestors,
      children: [for (final child in children) child.limitNew(newLeft)],
      cards: cards,
      hasMoreCards: cards.length == cardLimit,
      isLoadingMoreCards: false,
      totalCardCount: counts.cardCount,
      totalDueCount: counts.dueCount,
      totalNewCount: min(counts.newCount, newLeft),
    );
  }

  Future<void> loadMoreCards() async {
    final current = state.asData?.value;
    if (current == null ||
        current.isLoadingMoreCards ||
        !current.hasMoreCards) {
      return;
    }

    state = AsyncData(current.copyWith(isLoadingMoreCards: true));
    // Goes stale when the page closes or reloads meanwhile; what this loads
    // is then out of date.
    final ref = this.ref;

    try {
      final cardRepo = ref.read(cardRepositoryProvider);
      // Offset pagination can skip/duplicate items if mid-list mutations
      // shift rows. Acceptable for now; keyset pagination is more robust
      // if this becomes a problem.
      final nextCards = await cardRepo.getByDeckId(
        deckId,
        limit: _cardPageSize,
        offset: current.cards.length,
      );
      if (!ref.mounted) return;

      if (nextCards.isEmpty) {
        state = AsyncData(
          current.copyWith(hasMoreCards: false, isLoadingMoreCards: false),
        );
        return;
      }

      state = AsyncData(
        current.copyWith(
          cards: [...current.cards, ...nextCards],
          hasMoreCards: nextCards.length == _cardPageSize,
          isLoadingMoreCards: false,
        ),
      );
    } catch (_) {
      if (!ref.mounted) return;
      state = AsyncData(current.copyWith(isLoadingMoreCards: false));
    }
  }

  Future<void> deleteChildDeck(String childDeckId) async {
    final sync = ref.read(syncServiceProvider.notifier);
    await ref.read(deckRepositoryProvider).delete(childDeckId);
    sync.schedulePush();
    if (!ref.mounted) return;
    ref.invalidateSelf();
    ref.invalidate(deckListProvider);
  }

  Future<void> moveChildDeck(String childDeckId, String? newParentId) async {
    final deckRepo = ref.read(deckRepositoryProvider);
    final sync = ref.read(syncServiceProvider.notifier);
    final deck = await deckRepo.getById(childDeckId);
    if (deck == null) return;

    await deckRepo.update(deck.copyWith(parentId: Optional.value(newParentId)));
    sync.schedulePush();
    if (!ref.mounted) return;
    ref.invalidateSelf();
    if (newParentId != null) {
      ref.invalidate(deckDetailProvider(newParentId));
    }
    ref.invalidate(deckListProvider);
  }

  Future<void> moveCard(String cardId, String newDeckId) async {
    final cardRepo = ref.read(cardRepositoryProvider);
    final sync = ref.read(syncServiceProvider.notifier);
    final card = await cardRepo.getById(cardId);
    if (card == null) return;

    await cardRepo.update(card.copyWith(deckId: newDeckId));
    sync.schedulePush();
    if (!ref.mounted) return;
    ref.invalidateSelf();
    ref.invalidate(deckListProvider);
  }

  Future<void> deleteCard(String cardId) async {
    final sync = ref.read(syncServiceProvider.notifier);
    final deckRepo = ref.read(deckRepositoryProvider);
    final allowance = ref.read(newCardAllowanceProvider);
    await ref.read(cardRepositoryProvider).delete(cardId);
    sync.schedulePush();
    if (!ref.mounted) return;
    ref.invalidate(deckListProvider);

    final (counts, newLeft) = await (
      deckRepo.getAggregatedCounts(deckId),
      allowance.leftToday(),
    ).wait;
    if (!ref.mounted) return;
    final current = state.asData?.value;
    if (current == null) return;

    state = AsyncData(
      current.copyWith(
        cards: [
          for (final card in current.cards)
            if (card.cardId != cardId) card,
        ],
        totalCardCount: counts.cardCount,
        totalDueCount: counts.dueCount,
        totalNewCount: min(counts.newCount, newLeft),
      ),
    );
  }
}
