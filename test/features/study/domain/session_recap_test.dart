import 'package:flutter_test/flutter_test.dart';
import 'package:lapse/features/cards/domain/flashcard.dart';
import 'package:lapse/features/study/domain/rating.dart';
import 'package:lapse/features/study/domain/review.dart';
import 'package:lapse/features/study/domain/session_recap.dart';

void main() {
  final today = DateTime(2026, 12, 30);

  Review review(String card, int days, [Rating rating = Rating.good]) => Review(
    cardId: card,
    reviewedAt: DateTime(2026, 12, 30, 12),
    rating: rating,
    scheduledDays: days,
    elapsedDays: 0,
    state: CardState.review,
  );

  /// One card per entry of [days], saying when it comes back, and [again] more
  /// ratings of the first one before that.
  SessionRecap recap(List<int> days, {int again = 0}) => SessionRecap([
    for (var i = 0; i < again; i++) review('0', 0, Rating.again),
    for (final (card, days) in days.indexed) review('$card', days),
  ], today: today);

  test('counts ratings apart from cards', () {
    final recap = SessionRecap([
      review('a', 0, Rating.again),
      review('b', 3),
      review('a', 0, Rating.again),
      review('a', 1, Rating.hard),
    ], today: today);

    expect(recap.cardCount, 2);
    expect(recap.ratingCounts, {
      Rating.again: 2,
      Rating.hard: 1,
      Rating.good: 1,
      Rating.easy: 0,
    });
  });

  test('says how the session went', () {
    for (final (recap, headline, detail) in [
      (
        recap([
          ...List.filled(9, 1),
          ...List.filled(8, 4),
          ...List.filled(8, 9),
        ], again: 39),
        '8 cards are safe for over a week',
        'You rated 25 cards 64 times. 9 come back tomorrow.',
      ),
      (
        recap([1, 1, 8]),
        '1 card is safe for over a week',
        'You went through 3 cards. 2 come back tomorrow.',
      ),
      // A week is not over a week.
      (
        recap([1, 1, 1, 1]),
        'You went through 4 cards',
        'All 4 come back tomorrow.',
      ),
      (
        recap([0, 7, 7], again: 4045),
        'You went through 3 cards',
        'You rated them 4,048 times. 1 comes back later today.',
      ),
      (recap([5, 5]), 'You went through 2 cards', 'Both come back on Jan 4.'),
      (
        recap([2], again: 2),
        'You went through 1 card',
        'You rated it 3 times. It comes back on Jan 1.',
      ),
      (
        recap([400]),
        '1 card is safe for over a week',
        'You went through 1 card. It comes back in Feb 2028.',
      ),
      (recap([]), 'No cards rated', ''),
    ]) {
      expect((recap.headline, recap.details.join(' ')), (headline, detail));
    }
  });

  test('counts days from 4am, also for a session that runs past it', () {
    final late = Review(
      cardId: 'a',
      reviewedAt: DateTime(2026, 12, 30, 3, 59),
      rating: Rating.good,
      scheduledDays: 2,
      elapsedDays: 0,
      state: CardState.review,
    );
    expect(SessionRecap([late], today: today).details, [
      'It comes back tomorrow.',
    ]);
  });
}
