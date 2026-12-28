import 'dart:math';

import 'package:fsrs/fsrs.dart' as fsrs;
import 'package:lapse/core/utils/study_day.dart';
import '../domain/rating.dart';
import '../domain/review.dart';
import '../../cards/domain/flashcard.dart';

/// Result of processing a review with FSRS
class FsrsResult {
  final Flashcard updatedCard;
  final Review review;

  FsrsResult({required this.updatedCard, required this.review});
}

class FsrsService {
  final fsrs.Scheduler _scheduler = fsrs.Scheduler();
  final DateTime Function() _now;

  FsrsService({DateTime Function()? clock}) : _now = clock ?? DateTime.now;

  /// Process a review and return updated card state
  FsrsResult processReview(Flashcard card, Rating rating) {
    try {
      // One clock reading for everything: with a second, slightly later one,
      // the interval below comes out just short and loses a day.
      final now = _now();
      final elapsedDays = _studyDaysSince(card.lastReview, now);
      final fsrsCard = _toFsrsCard(card, now, elapsedDays);
      final result = _scheduler.reviewCard(
        fsrsCard,
        _toFsrsRating(rating),
        reviewDateTime: now.toUtc(),
      );
      final updatedFsrsCard = result.card;

      double safeDouble(double? value) {
        if (value == null || value.isNaN || value.isInfinite) return 0.0;
        return value;
      }

      // Cap at ~100 years — FSRS can produce extreme due dates for easy ratings on new cards
      final scheduledDays = updatedFsrsCard.due
          .difference(now)
          .inDays
          .clamp(0, 36500);

      final newState = _fromFsrsState(updatedFsrsCard.state);

      // Only forgetting a learned card counts, not Again on a learning step.
      final isLapse =
          rating == Rating.again && card.cardState == CardState.review;

      final updatedCard = card.copyWith(
        dueDate: updatedFsrsCard.due,
        stability: safeDouble(updatedFsrsCard.stability),
        difficulty: safeDouble(updatedFsrsCard.difficulty),
        elapsedDays: elapsedDays,
        scheduledDays: scheduledDays,
        cardState: newState,
        step: updatedFsrsCard.step,
        reps: card.reps + 1,
        lapses: isLapse ? card.lapses + 1 : card.lapses,
        lastReview: now,
      );

      final review = Review(
        cardId: card.cardId,
        rating: rating,
        reviewedAt: now,
        elapsedDays: elapsedDays,
        scheduledDays: scheduledDays,
        state: card.cardState,
        userId: card.userId,
      );

      return FsrsResult(updatedCard: updatedCard, review: review);
    } catch (e) {
      throw Exception('Failed to process review: $e');
    }
  }

  /// Study days from [lastReview] to [now]. Never negative, even if another
  /// device with a fast clock did the last review.
  static int _studyDaysSince(DateTime? lastReview, DateTime now) =>
      lastReview == null
      ? 0
      : max(0, StudyDay.daysBetween(StudyDay.of(lastReview), StudyDay.of(now)));

  /// Convert Flashcard to fsrs Card, passing state and step for non-new cards
  /// so FSRS knows where the card is in the learning sequence.
  ///
  /// The package counts the days since the last review in blocks of 24 hours,
  /// so a card seen yesterday evening and again this morning would count as
  /// reviewed twice on one day, and get too short an interval. It's given the
  /// last review as a whole number of [elapsedDays] before [now] instead.
  fsrs.Card _toFsrsCard(Flashcard card, DateTime now, int elapsedDays) {
    final cardId = int.tryParse(card.cardId) ?? card.cardId.hashCode;

    if (card.cardState == CardState.newCard) {
      return fsrs.Card(cardId: cardId, due: card.dueDate);
    }

    return fsrs.Card(
      cardId: cardId,
      due: card.dueDate,
      state: _toFsrsState(card.cardState),
      step: card.step,
      stability: card.stability,
      difficulty: card.difficulty,
      lastReview: card.lastReview == null
          ? null
          : now.toUtc().subtract(Duration(days: elapsedDays)),
    );
  }

  fsrs.Rating _toFsrsRating(Rating appRating) {
    return switch (appRating) {
      Rating.again => fsrs.Rating.again,
      Rating.hard => fsrs.Rating.hard,
      Rating.good => fsrs.Rating.good,
      Rating.easy => fsrs.Rating.easy,
    };
  }

  fsrs.State _toFsrsState(CardState appState) {
    return switch (appState) {
      CardState.newCard => fsrs.State.learning,
      CardState.learning => fsrs.State.learning,
      CardState.review => fsrs.State.review,
      CardState.relearning => fsrs.State.relearning,
    };
  }

  CardState _fromFsrsState(fsrs.State fsrsState) {
    return switch (fsrsState) {
      fsrs.State.learning => CardState.learning,
      fsrs.State.review => CardState.review,
      fsrs.State.relearning => CardState.relearning,
    };
  }
}
