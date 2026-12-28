import 'package:flutter/foundation.dart';
import 'package:lapse/core/database/database_helper.dart';
import 'package:lapse/core/database/database_constants.dart';
import 'package:lapse/core/domain/sync_status.dart';
import 'package:lapse/core/utils/study_day.dart';
import 'package:lapse/features/cards/domain/flashcard.dart';
import 'package:lapse/features/study/domain/review.dart';

class ReviewRepository {
  /// Reviews kept per device, newest first. Matches the server, which prunes
  /// each account to the same count (migration `prune_reviews`).
  static const keepNewest = 10000;

  final DatabaseHelper _dbHelper;

  ReviewRepository({DatabaseHelper? dbHelper})
    : _dbHelper = dbHelper ?? DatabaseHelper.instance;

  // Persists a new review record to the database
  Future<void> addReview(Review review) async {
    // Validation logic
    if (review.cardId.trim().isEmpty) {
      throw ArgumentError('cardId cannot be empty or whitespace');
    }
    if (review.scheduledDays < 0) {
      throw ArgumentError('scheduledDays cannot be negative');
    }
    if (review.elapsedDays < 0) {
      throw ArgumentError('elapsedDays cannot be negative');
    }

    final db = await _dbHelper.database;
    final syncReady = review.copyWith(syncStatus: SyncStatus.pending);
    await db.insert(DatabaseConstants.tableReviews, syncReady.toMap());
  }

  /// Deletes one review. Only for undoing a rating that hasn't been uploaded:
  /// the server keeps every review it receives.
  Future<void> delete(String reviewId) async {
    final db = await _dbHelper.database;
    await db.delete(
      DatabaseConstants.tableReviews,
      where: '${DatabaseConstants.colReviewId} = ?',
      whereArgs: [reviewId],
    );
  }

  /// Fetches all historical reviews for cardId from the database.
  Future<List<Review>> getReviewsForCard(String cardId) async {
    final db = await _dbHelper.database;
    final maps = await db.query(
      DatabaseConstants.tableReviews,
      where: '${DatabaseConstants.colCardId} = ?',
      whereArgs: [cardId],
      orderBy: '${DatabaseConstants.colReviewedAt} DESC',
    );
    return maps.map(Review.fromMap).toList();
  }

  /// How many cards had their first review at or after [since], on any device
  /// whose reviews have reached this one.
  Future<int> countNewCardsStarted({required DateTime since}) async {
    final db = await _dbHelper.database;
    // Two devices that were both offline can each have started the same card.
    final rows = await db.rawQuery(
      'SELECT COUNT(DISTINCT ${DatabaseConstants.colCardId}) AS c '
      'FROM ${DatabaseConstants.tableReviews} '
      'WHERE ${DatabaseConstants.colReviewedAt} >= ? '
      'AND ${DatabaseConstants.colState} = ?',
      [since.toUtc().toIso8601String(), CardState.newCard.index],
    );
    return rows.first['c'] as int;
  }

  /// How many reviews were done on each study day that has any.
  Future<Map<DateTime, int>> countByStudyDay() async {
    final db = await _dbHelper.database;
    final rows = await db.rawQuery(
      'SELECT ${StudyDay.sqlOf(DatabaseConstants.colReviewedAt)} AS day, '
      'COUNT(*) AS c '
      'FROM ${DatabaseConstants.tableReviews} '
      'GROUP BY day',
    );
    return {
      for (final row in rows)
        DateTime.parse(row['day'] as String): row['c'] as int,
    };
  }

  /// Returns all reviews with pending sync status.
  Future<List<Review>> getUnsynced() async {
    final db = await _dbHelper.database;
    final rows = await db.query(
      DatabaseConstants.tableReviews,
      where: '${DatabaseConstants.colSyncStatus} = ?',
      whereArgs: [SyncStatus.pending.name],
    );
    return rows.map(Review.fromMap).toList();
  }

  /// Deletes all but the newest [keep] reviews (by `reviewed_at`) and returns
  /// how many were removed. Run at startup; an unsynced review old enough to
  /// be removed here would be pruned by the server right after upload anyway.
  Future<int> pruneToNewest({int keep = keepNewest}) async {
    final db = await _dbHelper.database;
    final removed = await db.rawDelete(
      'DELETE FROM ${DatabaseConstants.tableReviews} '
      'WHERE ${DatabaseConstants.colReviewId} IN ('
      'SELECT ${DatabaseConstants.colReviewId} '
      'FROM ${DatabaseConstants.tableReviews} '
      'ORDER BY ${DatabaseConstants.colReviewedAt} DESC, '
      '${DatabaseConstants.colReviewId} DESC '
      'LIMIT -1 OFFSET ?)',
      [keep],
    );
    if (removed > 0) {
      debugPrint('[Reviews] Pruned $removed reviews beyond the newest $keep');
    }
    return removed;
  }

  /// Marks the given review IDs as synced.
  Future<void> markSynced(List<String> reviewIds) async {
    if (reviewIds.isEmpty) return;
    final db = await _dbHelper.database;
    final placeholders = List.filled(reviewIds.length, '?').join(', ');
    await db.update(
      DatabaseConstants.tableReviews,
      {DatabaseConstants.colSyncStatus: SyncStatus.synced.name},
      where: '${DatabaseConstants.colReviewId} IN ($placeholders)',
      whereArgs: reviewIds,
    );
  }
}
