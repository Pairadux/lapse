import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lapse/features/cards/data/card_repository_provider.dart';
import 'package:lapse/features/decks/presentation/providers/deck_list_provider.dart';
import 'package:lapse/features/decks/presentation/providers/deck_list_state.dart';
import 'package:lapse/features/study/data/review_repository_provider.dart';
import 'package:lapse/features/study/domain/today.dart';
import 'package:lapse/features/study/presentation/providers/new_card_limit_provider.dart';
import 'package:lapse/features/study/presentation/providers/review_stats_provider.dart';

typedef HomeState = ({DeckListState list, Today today});

/// What the home screen shows. It follows [deckListProvider], so invalidate
/// that one after a change to decks, cards or reviews.
final homeProvider = FutureProvider.autoDispose<HomeState>((ref) async {
  final (list, stats, perDay) = await (
    ref.watch(deckListProvider.future),
    loadReviewStats(
      ref.watch(reviewRepositoryProvider),
      ref.watch(cardRepositoryProvider),
    ),
    ref.watch(newCardLimitProvider.future),
  ).wait;
  return (
    list: list,
    today: Today(
      cardCount: list.totalCardCount,
      dueCount: list.totalDueCount,
      newCount: list.totalNewCount,
      newWaiting: list.totalUnstartedCount,
      extraNewCards: NewCardLimitNotifier.extraNewCards(
        waiting: list.totalUnstartedCount,
        perDay: perDay,
      ),
      activity: stats.activity,
      forecast: stats.forecast,
    ),
  );
});
