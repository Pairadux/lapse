import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lapse/core/sync/sync_service.dart';
import 'package:lapse/core/utils/refresh_on_resume.dart';
import 'package:lapse/features/decks/data/deck_repository_provider.dart';
import 'package:lapse/features/decks/domain/deck.dart';
import 'package:lapse/features/decks/presentation/providers/deck_list_state.dart';
import 'package:lapse/features/study/presentation/providers/new_card_limit_provider.dart';

final deckListProvider = AsyncNotifierProvider<DeckListNotifier, DeckListState>(
  DeckListNotifier.new,
);

class DeckListNotifier extends AsyncNotifier<DeckListState> {
  @override
  Future<DeckListState> build() async {
    refreshOnResume(ref);
    final repo = ref.watch(deckRepositoryProvider);
    final allowance = ref.watch(newCardAllowanceProvider);
    final (decks, newLeft) = await (
      repo.getDecksWithCounts(),
      allowance.leftToday(),
    ).wait;
    return DeckListState(decks, newLeft: newLeft);
  }

  Future<void> createDeck(Deck deck) async {
    final repo = ref.read(deckRepositoryProvider);
    await repo.create(deck);
    ref.invalidateSelf();
    ref.read(syncServiceProvider.notifier).schedulePush();
  }

  Future<void> updateDeck(Deck deck) async {
    final repo = ref.read(deckRepositoryProvider);
    await repo.update(deck);
    ref.invalidateSelf();
    ref.read(syncServiceProvider.notifier).schedulePush();
  }

  Future<void> deleteDeck(String deckId) async {
    final repo = ref.read(deckRepositoryProvider);
    await repo.delete(deckId);
    ref.invalidateSelf();
    ref.read(syncServiceProvider.notifier).schedulePush();
  }
}
