import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lapse/core/routing/routes.dart';
import 'package:lapse/core/utils/count_label.dart';
import 'package:lapse/features/decks/data/deck_repository_provider.dart';
import 'package:lapse/features/study/presentation/providers/new_card_limit_provider.dart';
import 'package:lapse/features/study/presentation/widgets/card_flight.dart';
import 'package:material_ui/material_ui.dart';

/// Opens a study session called [name] over the deck [deckId] and its
/// sub-decks, or over every deck if it's null. If there's nothing left to study
/// today, it says so instead, and offers more new cards if any are waiting.
/// With [extraNewCards], it starts right away with what's due and that many new
/// cards, whatever today's limit.
///
/// [takeOff] is called right before the session opens, for a card that flies
/// into it. Returns where that card flies back from, or null if it doesn't, as
/// when the session was left early.
Future<Offset?> startStudy(
  BuildContext context,
  WidgetRef ref, {
  required String? deckId,
  required String name,
  int? extraNewCards,
  CardTakeoff? Function()? takeOff,
}) async {
  // Cards come due while a page is open, so count again instead of going by
  // the number on it.
  final deckRepo = ref.read(deckRepositoryProvider);
  final (counts, newLeft) = await (
    deckRepo.getAggregatedCounts(deckId),
    ref.read(newCardAllowanceProvider).leftToday(),
  ).wait;
  if (!context.mounted) return null;

  // Null studies what's left of today's limit.
  int? newCards = extraNewCards;
  if (newCards == null &&
      counts.dueCount == 0 &&
      min(counts.newCount, newLeft) == 0) {
    final perDay = await ref.read(newCardLimitProvider.future);
    if (!context.mounted) return null;
    newCards = await _offerMoreNewCards(
      context,
      cardCount: counts.cardCount,
      waiting: counts.newCount,
      perDay: perDay,
    );
    if (newCards == null) return null;
  }

  final deckIds = await deckRepo.getDescendantIds(deckId);
  if (!context.mounted) return null;
  return context.push<Offset>(
    deckId == null ? Routes.studyAll : Routes.studyPath(deckId),
    extra: {
      'name': name,
      'deckIds': deckIds,
      'newCards': newCards,
      'takeoff': takeOff?.call(),
    },
  );
}

/// Says there's nothing left to study today and, if new cards are [waiting],
/// offers another day's worth. Returns how many to study, or null for none.
Future<int?> _offerMoreNewCards(
  BuildContext context, {
  required int cardCount,
  required int waiting,
  required int perDay,
}) {
  final more = NewCardLimitNotifier.extraNewCards(
    waiting: waiting,
    perDay: perDay,
  );
  return showDialog<int>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(cardCount == 0 ? 'No cards yet' : 'All caught up!'),
      content: Text(switch ((cardCount, waiting)) {
        (0, _) => 'Add some cards before studying.',
        (_, 0) => 'No cards are due right now.',
        _ =>
          "No cards are due, and you've reached today's limit for new "
              'cards. ${countLabel(waiting, 'new card')} left.',
      }),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('OK'),
        ),
        if (waiting > 0)
          TextButton(
            onPressed: () => Navigator.pop(context, more),
            child: Text('Study $more more'),
          ),
      ],
    ),
  );
}
