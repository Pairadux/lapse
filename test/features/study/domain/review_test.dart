import 'package:flutter_test/flutter_test.dart';
import 'package:lapse/core/database/database_constants.dart';
import 'package:lapse/core/domain/sync_status.dart';
import 'package:lapse/features/cards/domain/flashcard.dart';
import 'package:lapse/features/study/domain/rating.dart';
import 'package:lapse/features/study/domain/review.dart';
import 'package:lapse/features/study/domain/review_session_summary.dart';

void main() {
  group('Review serialization', () {
    Review review(Rating rating, DateTime at) => Review(
      cardId: 'card-1',
      reviewedAt: at,
      rating: rating,
      scheduledDays: 1,
      elapsedDays: 0,
      state: CardState.learning,
      syncStatus: SyncStatus.pending,
    );

    test('stores ratings as the 1–4 values the server accepts', () {
      for (final rating in Rating.values) {
        final stored = review(rating, DateTime.utc(2026)).toMap();
        expect(stored[DatabaseConstants.colRating], rating.value);
        expect(stored[DatabaseConstants.colRating], inInclusiveRange(1, 4));
      }
    });

    test('stores local review times as UTC', () {
      final local = DateTime(2026, 3, 1, 21, 30);
      final stored = review(Rating.good, local).toMap();
      expect(
        stored[DatabaseConstants.colReviewedAt],
        local.toUtc().toIso8601String(),
      );
      expect(stored[DatabaseConstants.colReviewedAt], endsWith('Z'));
    });

    test('round-trips through toMap and fromMap', () {
      for (final rating in Rating.values) {
        final original = review(rating, DateTime.utc(2026, 3, 1, 2, 30));
        expect(Review.fromMap(original.toMap()), original);
      }
    });

    test('rejects stored ratings outside 1–4', () {
      expect(() => Rating.fromValue(0), throwsArgumentError);
      expect(() => Rating.fromValue(5), throwsArgumentError);
    });
  });

  test('ReviewSessionSummary stores its times as UTC', () {
    final start = DateTime(2026, 3, 1, 21);
    final stored = ReviewSessionSummary(
      date: '2026-03-01',
      startedAt: start,
      endedAt: start.add(const Duration(minutes: 10)),
      updatedAt: start,
    ).toMap();

    for (final col in [
      DatabaseConstants.colStartedAt,
      DatabaseConstants.colEndedAt,
      DatabaseConstants.colUpdatedAt,
    ]) {
      expect(stored[col], endsWith('Z'), reason: col);
    }
  });
}
