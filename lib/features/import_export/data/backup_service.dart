import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lapse/core/database/database_constants.dart';
import 'package:lapse/core/database/database_helper.dart';
import 'package:lapse/core/domain/sync_status.dart';
import 'package:lapse/features/auth/application/auth_service.dart';
import 'package:lapse/features/cards/domain/flashcard.dart';
import 'package:lapse/features/decks/domain/deck.dart';
import 'package:lapse/features/import_export/domain/backup.dart';
import 'package:lapse/features/study/domain/review.dart';
import 'package:sqflite/sqflite.dart';

final backupServiceProvider = Provider<BackupService>((ref) => BackupService());

typedef _Row = Map<String, Object?>;

/// Makes a [Backup] of this device's study data, and restores one.
///
/// Restoring never deletes anything. It adds the decks, cards and reviews that
/// aren't here, deleted ones included. Of a deck or card that is here, the
/// version edited last stays, as in a sync.
class BackupService {
  final DatabaseHelper _dbHelper;
  final AuthService _authService;

  BackupService({DatabaseHelper? dbHelper, AuthService? authService})
    : _dbHelper = dbHelper ?? DatabaseHelper.instance,
      _authService = authService ?? AuthService();

  Future<Backup> create() async {
    final db = await _dbHelper.database;
    // One transaction, so a sync can't change the data in between.
    return db.transaction((txn) async {
      const notDeleted = '${DatabaseConstants.colIsDeleted} = 0';
      final decks = (await txn.query(
        DatabaseConstants.tableDecks,
        where: notDeleted,
      )).map(Deck.fromMap).toList();
      final deckIds = {for (final deck in decks) deck.deckId};
      final cards =
          (await txn.query(DatabaseConstants.tableCards, where: notDeleted))
              .map(Flashcard.fromMap)
              .where((c) => deckIds.contains(c.deckId))
              .toList();
      final cardIds = {for (final card in cards) card.cardId};
      final reviews = (await txn.query(
        DatabaseConstants.tableReviews,
      )).map(Review.fromMap).where((r) => cardIds.contains(r.cardId)).toList();
      return Backup(
        createdAt: DateTime.now(),
        decks: decks,
        cards: cards,
        reviews: reviews,
      );
    });
  }

  /// Works out what restoring [backup] would do, without writing anything.
  Future<RestorePlan> plan(Backup backup) async => _plan(
    await _dbHelper.database,
    backup,
    await _authService.getCurrentUserId(),
  );

  /// Restores [backup] in one transaction: if any write fails, nothing is
  /// saved. Run it with `SyncServiceNotifier.withoutSync`, so no sync uploads
  /// cards before their restored deck.
  Future<void> restore(Backup backup) async {
    final userId = await _authService.getCurrentUserId();
    final db = await _dbHelper.database;
    await db.transaction((txn) async {
      final plan = await _plan(txn, backup, userId);
      final batch = txn.batch();
      void write(String table, String idColumn, Iterable<_Row> rows) {
        for (final row in rows) {
          // Not a replace: that would delete the row first, and with it the
          // cards of a deck or the reviews of a card.
          batch.insert(table, row, conflictAlgorithm: ConflictAlgorithm.ignore);
          batch.update(
            table,
            row,
            where: '$idColumn = ?',
            whereArgs: [row[idColumn]],
          );
        }
      }

      write(
        DatabaseConstants.tableDecks,
        DatabaseConstants.colDeckId,
        plan.decks.all,
      );
      write(
        DatabaseConstants.tableCards,
        DatabaseConstants.colCardId,
        plan.cards.all,
      );
      for (final review in plan.reviews) {
        batch.insert(
          DatabaseConstants.tableReviews,
          review,
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
      }
      await batch.commit(noResult: true);
    });
  }

  Future<RestorePlan> _plan(
    DatabaseExecutor db,
    Backup backup,
    String userId,
  ) async {
    final localDecks = await _localRows(
      db,
      DatabaseConstants.tableDecks,
      DatabaseConstants.colDeckId,
      [DatabaseConstants.colParentId],
    );
    final localCards = await _localRows(
      db,
      DatabaseConstants.tableCards,
      DatabaseConstants.colCardId,
    );
    final reviewIds = {
      for (final row in await db.query(
        DatabaseConstants.tableReviews,
        columns: [DatabaseConstants.colReviewId],
      ))
        row[DatabaseConstants.colReviewId],
    };

    final decks = _compare(
      [for (final deck in backup.decks) deck.toMap()],
      DatabaseConstants.colDeckId,
      localDecks,
      userId,
    );
    _fixParents(decks, localDecks);
    final cards = _compare(
      [for (final card in backup.cards) card.toMap()],
      DatabaseConstants.colCardId,
      localCards,
      userId,
    );
    return RestorePlan(
      decks: decks,
      cards: cards,
      reviews: [
        for (final review in backup.reviews)
          if (!reviewIds.contains(review.reviewId))
            _toSync(review.toMap(), userId),
      ],
      decksAfter: _countLive(localDecks) + decks.added.length,
      cardsAfter: _countLive(localCards) + cards.added.length,
    );
  }

  /// Every row of [table], deleted ones included, by id.
  Future<Map<String, _Row>> _localRows(
    DatabaseExecutor db,
    String table,
    String idColumn, [
    List<String> extraColumns = const [],
  ]) async => {
    for (final row in await db.query(
      table,
      columns: [
        idColumn,
        DatabaseConstants.colUpdatedAt,
        DatabaseConstants.colIsDeleted,
        ...extraColumns,
      ],
    ))
      row[idColumn] as String: row,
  };

  static bool _isLive(_Row row) => row[DatabaseConstants.colIsDeleted] == 0;

  static int _countLive(Map<String, _Row> rows) =>
      rows.values.where(_isLive).length;

  static DateTime _editedAt(_Row row) =>
      DateTime.parse(row[DatabaseConstants.colUpdatedAt] as String);

  static _Row _toSync(_Row row, String userId) => {
    ...row,
    DatabaseConstants.colUserId: userId,
    DatabaseConstants.colSyncStatus: SyncStatus.pending.name,
  };

  /// Sorts out which of the backup's [rows] to write over the [local] ones.
  ///
  /// Bringing back a deleted row is an edit made now: with its old time, the
  /// server would keep it deleted. The same goes for a row this device doesn't
  /// have, since the account may know it as deleted. Without an account it
  /// keeps its time, so that signing in later doesn't undo newer studying that
  /// the account has from another device.
  RestoredRows _compare(
    List<_Row> rows,
    String idColumn,
    Map<String, _Row> local,
    String userId,
  ) {
    final now = DateTime.now().toUtc().toIso8601String();
    final added = <_Row>[];
    final updated = <_Row>[];
    for (final row in rows) {
      final here = local[row[idColumn]];
      if (here == null || !_isLive(here)) {
        final keepsTime = here == null && userId.isEmpty;
        added.add({
          ..._toSync(row, userId),
          if (!keepsTime) DatabaseConstants.colUpdatedAt: now,
        });
      } else if (_editedAt(row).isAfter(_editedAt(here))) {
        updated.add(_toSync(row, userId));
      }
    }
    return RestoredRows(added: added, updated: updated);
  }

  /// Moves restored decks to the top level if their parent won't exist, or if
  /// they'd end up inside themselves: the backup and this device can each have
  /// moved one deck into the other. Neither would show up anywhere.
  void _fixParents(RestoredRows decks, Map<String, _Row> localDecks) {
    final parents = {
      for (final row in [...localDecks.values.where(_isLive), ...decks.all])
        row[DatabaseConstants.colDeckId]: row[DatabaseConstants.colParentId],
    };
    bool isInsideItself(Object? deckId) {
      final seen = <Object?>{};
      var parent = parents[deckId];
      while (parent != null && seen.add(parent)) {
        if (parent == deckId) return true;
        parent = parents[parent];
      }
      return false;
    }

    for (final row in decks.all) {
      final deckId = row[DatabaseConstants.colDeckId];
      final parent = row[DatabaseConstants.colParentId];
      if (parent == null) continue;
      if (!parents.containsKey(parent) || isInsideItself(deckId)) {
        row[DatabaseConstants.colParentId] = null;
        parents[deckId] = null;
      }
    }
  }
}

/// The rows of one table that a restore writes.
class RestoredRows {
  /// Those that aren't here, or were deleted.
  final List<Map<String, Object?>> added;

  /// Those that replace an older version.
  final List<Map<String, Object?>> updated;

  const RestoredRows({required this.added, required this.updated});

  Iterable<Map<String, Object?>> get all => added.followedBy(updated);
}

/// What restoring a backup does, worked out by [BackupService.plan].
class RestorePlan {
  final RestoredRows decks;
  final RestoredRows cards;

  /// The reviews that aren't here.
  final List<Map<String, Object?>> reviews;

  /// How many decks and cards there would be in all, for comparing with
  /// `AccountLimits`.
  final int decksAfter;
  final int cardsAfter;

  const RestorePlan({
    required this.decks,
    required this.cards,
    required this.reviews,
    required this.decksAfter,
    required this.cardsAfter,
  });

  /// Whether everything in the backup is here already.
  bool get isEmpty => decks.all.isEmpty && cards.all.isEmpty && reviews.isEmpty;
}
