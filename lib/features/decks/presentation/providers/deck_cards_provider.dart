import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lapse/features/cards/data/card_repository_provider.dart';
import 'package:lapse/features/cards/domain/flashcard.dart';
import 'package:lapse/features/decks/data/deck_repository_provider.dart';
import 'package:lapse/features/decks/presentation/providers/deck_detail_provider.dart';

/// Every card in a deck and its sub-decks, to search on the deck's page.
///
/// It loads again whenever that page does, so results are never older.
final deckCardsProvider = FutureProvider.autoDispose
    .family<List<Flashcard>, String>((ref, deckId) async {
      final deckRepo = ref.watch(deckRepositoryProvider);
      final cardRepo = ref.watch(cardRepositoryProvider);
      await ref.watch(deckDetailProvider(deckId).future);

      return cardRepo.getByDeckIds(await deckRepo.getDescendantIds(deckId));
    });
