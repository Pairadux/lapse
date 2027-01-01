import 'package:lapse/features/study/application/fsrs_service.dart';
import 'package:lapse/features/study/domain/rating.dart';
import 'package:lapse/features/study/domain/review.dart';
import 'package:lapse/features/study/domain/study_session.dart';
import 'package:lapse/features/cards/domain/due_rule.dart';
import 'package:lapse/features/cards/domain/flashcard.dart';

/// Manages study session flow and card rating
class StudySessionService {
  /// How early a learning card may be shown when nothing else is due.
  /// Matches Anki's default learn-ahead limit.
  static const learnAheadLimit = Duration(minutes: 20);

  final FsrsService _fsrsService;
  final DateTime Function() _now;

  StudySessionService({FsrsService? fsrsService, DateTime Function()? clock})
    : _fsrsService = fsrsService ?? FsrsService(),
      _now = clock ?? DateTime.now;

  /// Initialize a new study session over [cards], due cards first.
  StudySession startSession(String deckId, List<Flashcard> cards) {
    return StudySession(
      deckId: deckId,
      cards: _orderUpcoming(cards, _now()),
      currentIndex: 0,
      completedReviews: [],
      startedAt: DateTime.now(),
      againCount: 0,
      hardCount: 0,
      goodCount: 0,
      easyCount: 0,
    );
  }

  /// Process card rating, update scheduling with FSRS, and advance session.
  /// A card still in learning stays in the session and comes back once its
  /// step has passed (see [_orderUpcoming]).
  StudySessionResult rateCard(
    StudySession session,
    Flashcard card,
    Rating rating,
  ) {
    try {
      final result = _fsrsService.processReview(card, rating);

      return StudySessionResult(
        session: _buildUpdatedSession(
          session,
          result.review,
          rating,
          result.updatedCard,
        ),
        updatedCard: result.updatedCard,
        review: result.review,
      );
    } catch (e) {
      throw Exception('Review failed to process: $e');
    }
  }

  /// Shows the new text and tags of [edited] wherever it's in [session]. The
  /// schedule stays the session's own.
  StudySession applyEdit(StudySession session, Flashcard edited) =>
      session.copyWith(
        cards: [
          for (final card in session.cards)
            card.cardId == edited.cardId
                ? card.copyWith(
                    front: edited.front,
                    back: edited.back,
                    tags: edited.tags,
                  )
                : card,
        ],
      );

  /// Drops a deleted card from what's left of [session], and its ratings, so
  /// the summary doesn't count it.
  StudySession removeCard(StudySession session, String cardId) {
    final upcoming = [
      for (final card in session.cards.skip(session.currentIndex))
        if (card.cardId != cardId) card,
    ];
    return session.copyWith(
      cards: [
        ...session.cards.take(session.currentIndex),
        ..._orderUpcoming(upcoming, _now()),
      ],
      completedReviews: [
        for (final review in session.completedReviews)
          if (review.cardId != cardId) review,
      ],
    );
  }

  StudySession _buildUpdatedSession(
    StudySession session,
    Review review,
    Rating rating,
    Flashcard updatedCard,
  ) {
    int againCount = session.againCount;
    int hardCount = session.hardCount;
    int goodCount = session.goodCount;
    int easyCount = session.easyCount;

    switch (rating) {
      case Rating.again:
        againCount++;
        break;
      case Rating.hard:
        hardCount++;
        break;
      case Rating.good:
        goodCount++;
        break;
      case Rating.easy:
        easyCount++;
        break;
    }

    final updatedCompletedReviews = List<Review>.from(session.completedReviews)
      ..add(review);

    final nextIndex = session.currentIndex + 1;
    final upcoming = session.cards.sublist(nextIndex);
    if (updatedCard.isLearning) upcoming.add(updatedCard);

    return StudySession(
      deckId: session.deckId,
      cards: [
        ...session.cards.take(nextIndex),
        ..._orderUpcoming(upcoming, _now()),
      ],
      currentIndex: nextIndex,
      completedReviews: updatedCompletedReviews,
      startedAt: session.startedAt,
      againCount: againCount,
      hardCount: hardCount,
      goodCount: goodCount,
      easyCount: easyCount,
    );
  }

  /// Returns [upcoming] with the card to study next moved to the front.
  ///
  /// In order of preference: a learning card whose step has passed (earliest
  /// first); the first card that is due, in queue order; and, when only
  /// cards still waiting out a step are left, the earliest of those if it's
  /// due within [learnAheadLimit]. Returns an empty list, which ends the
  /// session, when even that card is further away.
  static List<Flashcard> _orderUpcoming(
    List<Flashcard> upcoming,
    DateTime now,
  ) {
    final isDue = DueRule(now).isDue;
    final soon = now.add(learnAheadLimit);
    Flashcard? earliest(Iterable<Flashcard> cards) => cards.isEmpty
        ? null
        : cards.reduce((a, b) => b.dueDate.isBefore(a.dueDate) ? b : a);

    final next =
        earliest(upcoming.where((card) => card.isLearning && isDue(card))) ??
        upcoming.where(isDue).firstOrNull ??
        earliest(upcoming.where((card) => !card.dueDate.isAfter(soon)));
    if (next == null) return [];
    return [next, ...upcoming.where((card) => !identical(card, next))];
  }
}

class StudySessionResult {
  final StudySession session;
  final Flashcard updatedCard;
  final Review review;

  StudySessionResult({
    required this.session,
    required this.updatedCard,
    required this.review,
  });
}
