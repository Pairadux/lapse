import 'package:lapse/core/database/database_constants.dart';
import 'package:lapse/core/database/database_helper.dart';
import 'package:lapse/core/domain/sync_status.dart';
import 'package:lapse/core/utils/study_day.dart';
import 'package:lapse/features/auth/application/auth_service.dart';
import 'package:lapse/features/cards/domain/card_tags.dart';
import 'package:lapse/features/cards/domain/due_rule.dart';
import 'package:lapse/features/cards/domain/flashcard.dart';
import 'package:lapse/features/cards/domain/furigana.dart';
import 'package:sqflite/sqflite.dart';

class CardRepository {
  /// The study day a card is due on, as [StudyDay.of] counts them.
  static const _dueStudyDay =
      "DATE(${DatabaseConstants.colDueDate}, 'localtime', "
      "'-${StudyDay.rolloverHour} hours')";

  final DatabaseHelper _dbHelper;
  final AuthService _authService;

  CardRepository({DatabaseHelper? dbHelper, AuthService? authService})
    : _dbHelper = dbHelper ?? DatabaseHelper.instance,
      _authService = authService ?? AuthService();

  /// Inserts [card] as pending sync. Pass [txn] to write inside a caller's
  /// transaction.
  Future<Flashcard> create(Flashcard card, {Transaction? txn}) async {
    final db = txn ?? await _dbHelper.database;
    final userId = card.userId.isEmpty
        ? await _authService.getCurrentUserId()
        : card.userId;
    final syncReady = card.copyWith(
      syncStatus: SyncStatus.pending,
      userId: userId,
    );
    await db.insert(DatabaseConstants.tableCards, syncReady.toMap());
    return syncReady;
  }

  Future<Flashcard?> getById(String cardId) async {
    final db = await _dbHelper.database;
    final rows = await db.query(
      DatabaseConstants.tableCards,
      where:
          '${DatabaseConstants.colCardId} = ? AND ${DatabaseConstants.colIsDeleted} = 0',
      whereArgs: [cardId],
    );
    if (rows.isEmpty) return null;
    return Flashcard.fromMap(rows.first);
  }

  /// Returns non-deleted cards for [deckId], ordered by creation time.
  /// Optional [limit]/[offset] support pagination. Pass [txn] to read inside
  /// a caller's transaction.
  Future<List<Flashcard>> getByDeckId(
    String deckId, {
    int? limit,
    int? offset,
    Transaction? txn,
  }) async {
    if (limit != null && limit <= 0) {
      throw ArgumentError.value(limit, 'limit', 'must be > 0');
    }
    if (offset != null && offset < 0) {
      throw ArgumentError.value(offset, 'offset', 'must be >= 0');
    }
    final db = txn ?? await _dbHelper.database;
    final rows = await db.query(
      DatabaseConstants.tableCards,
      where:
          '${DatabaseConstants.colDeckId} = ? AND ${DatabaseConstants.colIsDeleted} = 0',
      whereArgs: [deckId],
      orderBy: DatabaseConstants.colCreatedAt,
      limit: limit,
      offset: offset,
    );
    return rows.map(Flashcard.fromMap).toList();
  }

  /// Returns the cards to study at [asOf] (defaults to now) in the given
  /// [deckIds]: the due ones in order of due date, then up to [newCards] that
  /// were never studied, oldest first.
  Future<List<Flashcard>> getDueCards(
    List<String> deckIds, {
    required int newCards,
    DateTime? asOf,
  }) async {
    final db = await _dbHelper.database;
    final placeholders = List.filled(deckIds.length, '?').join(', ');
    final inDecks =
        '${DatabaseConstants.colDeckId} IN ($placeholders) '
        'AND ${DatabaseConstants.colIsDeleted} = 0';
    final due = await db.query(
      DatabaseConstants.tableCards,
      where:
          '$inDecks AND ${DatabaseConstants.colCardState} != ? '
          'AND ${DueRule.sql()}',
      whereArgs: [
        ...deckIds,
        CardState.newCard.index,
        ...DueRule(asOf ?? DateTime.now()).sqlArgs,
      ],
      orderBy: DatabaseConstants.colDueDate,
    );
    final unstarted = await db.query(
      DatabaseConstants.tableCards,
      where: '$inDecks AND ${DatabaseConstants.colCardState} = ?',
      whereArgs: [...deckIds, CardState.newCard.index],
      orderBy: DatabaseConstants.colDueDate,
      limit: newCards,
    );
    return [...due, ...unstarted].map(Flashcard.fromMap).toList();
  }

  /// Returns the number of non-deleted cards in all decks.
  Future<int> countAll() async {
    final db = await _dbHelper.database;
    final result = await db.rawQuery(
      'SELECT COUNT(*) AS c FROM ${DatabaseConstants.tableCards} '
      'WHERE ${DatabaseConstants.colIsDeleted} = 0',
    );
    return result.first['c'] as int;
  }

  /// Returns the number of non-deleted cards in [deckId].
  Future<int> countByDeckId(String deckId) async {
    final db = await _dbHelper.database;
    final result = await db.rawQuery(
      'SELECT COUNT(*) AS c FROM ${DatabaseConstants.tableCards} '
      'WHERE ${DatabaseConstants.colDeckId} = ? AND ${DatabaseConstants.colIsDeleted} = 0',
      [deckId],
    );
    return result.first['c'] as int;
  }

  /// Returns all non-deleted cards across all decks, ordered by creation time.
  Future<List<Flashcard>> getAllCards() async {
    final db = await _dbHelper.database;
    final rows = await db.query(
      DatabaseConstants.tableCards,
      where: '${DatabaseConstants.colIsDeleted} = 0',
      orderBy: DatabaseConstants.colCreatedAt,
    );
    return rows.map(Flashcard.fromMap).toList();
  }

  /// Returns non-deleted cards belonging to any of the given [deckIds].
  Future<List<Flashcard>> getByDeckIds(List<String> deckIds) async {
    if (deckIds.isEmpty) return [];
    final db = await _dbHelper.database;
    final placeholders = List.filled(deckIds.length, '?').join(',');
    final rows = await db.query(
      DatabaseConstants.tableCards,
      where:
          '${DatabaseConstants.colDeckId} IN ($placeholders) AND ${DatabaseConstants.colIsDeleted} = 0',
      whereArgs: deckIds,
      orderBy: DatabaseConstants.colCreatedAt,
    );
    return rows.map(Flashcard.fromMap).toList();
  }

  /// Returns the number of non-deleted cards due on each study day. New cards
  /// aren't on a schedule yet, so they're left out.
  Future<Map<DateTime, int>> getDueDateCounts() async {
    final db = await _dbHelper.database;
    final rows = await db.rawQuery(
      'SELECT $_dueStudyDay AS day, COUNT(*) AS c '
      'FROM ${DatabaseConstants.tableCards} '
      'WHERE ${DatabaseConstants.colIsDeleted} = 0 '
      'AND ${DatabaseConstants.colCardState} != ${CardState.newCard.index} '
      'GROUP BY day',
    );
    return {
      for (final row in rows)
        DateTime.parse(row['day'] as String): row['c'] as int,
    };
  }

  /// Returns the study days, from today on, that have non-deleted cards due.
  Future<List<DateTime>> getDistinctDueDates() async {
    final db = await _dbHelper.database;
    final today = StudyDay.of(DateTime.now());
    final rows = await db.rawQuery(
      'SELECT DISTINCT $_dueStudyDay AS day '
      'FROM ${DatabaseConstants.tableCards} '
      'WHERE ${DatabaseConstants.colIsDeleted} = 0 '
      'AND $_dueStudyDay >= DATE(?) '
      'ORDER BY day ASC',
      [today.toIso8601String()],
    );
    return rows.map((row) => DateTime.parse(row['day'] as String)).toList();
  }

  /// Every tag on a non-deleted card, and those they sit inside, in
  /// alphabetical order.
  Future<List<String>> getAllTags() async {
    final db = await _dbHelper.database;
    final rows = await db.query(
      DatabaseConstants.tableCards,
      distinct: true,
      columns: [DatabaseConstants.colTags],
      where:
          "${DatabaseConstants.colIsDeleted} = 0 AND ${DatabaseConstants.colTags} != '[]'",
    );
    return CardTags.tree([
      for (final row in rows)
        ...CardTags.decode(row[DatabaseConstants.colTags] as String),
    ]);
  }

  /// Returns true if [deckId] has a non-deleted card with the same [front],
  /// ignoring case and compared as [isSameCardText] does. Use [excludeCardId]
  /// to skip self when editing.
  Future<bool> frontExistsInDeck({
    required String front,
    required String deckId,
    String? excludeCardId,
  }) async {
    final db = await _dbHelper.database;
    final whereParts = <String>[
      '${DatabaseConstants.colIsDeleted} = 0',
      '${DatabaseConstants.colDeckId} = ?',
    ];
    final whereArgs = <Object>[deckId];

    if (excludeCardId != null) {
      whereParts.add('${DatabaseConstants.colCardId} != ?');
      whereArgs.add(excludeCardId);
    }

    final rows = await db.query(
      DatabaseConstants.tableCards,
      columns: [DatabaseConstants.colFront],
      where: whereParts.join(' AND '),
      whereArgs: whereArgs,
    );
    final target = front.trim().toLowerCase();
    return rows.any(
      (row) => isSameCardText(
        (row[DatabaseConstants.colFront] as String).toLowerCase(),
        target,
      ),
    );
  }

  /// Writes every column of [card], so it must hold the stored row's current
  /// values. To save an edit or a review made from an older copy, use
  /// [updateText] or [updateSchedule].
  Future<Flashcard> update(Flashcard card) async {
    final db = await _dbHelper.database;
    final updated = card.copyWith(
      updatedAt: DateTime.now(),
      syncStatus: SyncStatus.pending,
    );
    await db.update(
      DatabaseConstants.tableCards,
      updated.toMap(),
      where: '${DatabaseConstants.colCardId} = ?',
      whereArgs: [card.cardId],
    );
    return updated;
  }

  /// Saves [card]'s schedule, as a review or undoing one changes it, and leaves
  /// its text, deck, and everything else as stored.
  Future<void> updateSchedule(Flashcard card) async {
    final db = await _dbHelper.database;
    await db.update(
      DatabaseConstants.tableCards,
      {
        ...card.scheduleToMap(),
        DatabaseConstants.colUpdatedAt: DateTime.now()
            .toUtc()
            .toIso8601String(),
        DatabaseConstants.colSyncStatus: SyncStatus.pending.name,
      },
      where: '${DatabaseConstants.colCardId} = ?',
      whereArgs: [card.cardId],
    );
  }

  /// Saves a card's text and tags and leaves its schedule, deck, and everything
  /// else as stored, since the caller's copy of the card may be out of date.
  /// Returns false, writing nothing, if the card was deleted.
  Future<bool> updateText(
    String cardId, {
    required String front,
    required String back,
    required List<String> tags,
  }) async {
    final db = await _dbHelper.database;
    final changed = await db.update(
      DatabaseConstants.tableCards,
      {
        DatabaseConstants.colFront: front,
        DatabaseConstants.colBack: back,
        DatabaseConstants.colTags: CardTags.encode(tags),
        DatabaseConstants.colUpdatedAt: DateTime.now()
            .toUtc()
            .toIso8601String(),
        DatabaseConstants.colSyncStatus: SyncStatus.pending.name,
      },
      where:
          '${DatabaseConstants.colCardId} = ? AND ${DatabaseConstants.colIsDeleted} = 0',
      whereArgs: [cardId],
    );
    return changed > 0;
  }

  /// Moves cards to [deckId], leaving their text and schedule as stored.
  /// Returns how many moved: deleted cards, and those already in that deck,
  /// aren't touched.
  Future<int> moveAll(Iterable<String> cardIds, String deckId) => _changeAll(
    cardIds,
    {DatabaseConstants.colDeckId: deckId},
    where: '${DatabaseConstants.colDeckId} != ?',
    whereArgs: [deckId],
  );

  Future<void> delete(String cardId) => deleteAll([cardId]);

  Future<void> deleteAll(Iterable<String> cardIds) =>
      _changeAll(cardIds, {DatabaseConstants.colIsDeleted: 1});

  /// Writes [values] to those of the cards that aren't deleted and match
  /// [where], in one transaction, and marks them to sync. Returns how many
  /// changed.
  Future<int> _changeAll(
    Iterable<String> cardIds,
    Map<String, Object?> values, {
    String? where,
    List<Object?> whereArgs = const [],
  }) async {
    final db = await _dbHelper.database;
    final row = {
      ...values,
      DatabaseConstants.colUpdatedAt: DateTime.now().toUtc().toIso8601String(),
      DatabaseConstants.colSyncStatus: SyncStatus.pending.name,
    };
    // One statement per card: a list of ids could pass SQLite's limit on
    // variables, which is 999 on older Android versions.
    final batch = db.batch();
    for (final cardId in cardIds) {
      batch.update(
        DatabaseConstants.tableCards,
        row,
        where: [
          '${DatabaseConstants.colCardId} = ?',
          '${DatabaseConstants.colIsDeleted} = 0',
          ?where,
        ].join(' AND '),
        whereArgs: [cardId, ...whereArgs],
      );
    }
    final changed = await batch.commit();
    return changed.cast<int>().fold<int>(0, (sum, count) => sum + count);
  }

  /// Returns all cards with pending sync status.
  Future<List<Flashcard>> getUnsynced() async {
    final db = await _dbHelper.database;
    final rows = await db.query(
      DatabaseConstants.tableCards,
      where: '${DatabaseConstants.colSyncStatus} = ?',
      whereArgs: [SyncStatus.pending.name],
    );
    return rows.map(Flashcard.fromMap).toList();
  }

  /// Marks the given cards as synced, guarded by [updated_at] to prevent
  /// a TOCTOU race: if a row was modified between push and markSynced,
  /// the guard ensures it stays pending for the next sync cycle.
  Future<void> markSynced(Map<String, String> idToUpdatedAt) async {
    if (idToUpdatedAt.isEmpty) return;
    final db = await _dbHelper.database;
    await db.transaction((txn) async {
      for (final entry in idToUpdatedAt.entries) {
        await txn.update(
          DatabaseConstants.tableCards,
          {DatabaseConstants.colSyncStatus: SyncStatus.synced.name},
          where:
              '${DatabaseConstants.colCardId} = ? AND ${DatabaseConstants.colUpdatedAt} = ?',
          whereArgs: [entry.key, entry.value],
        );
      }
    });
  }
}
