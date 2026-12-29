import 'package:lapse/core/database/database_constants.dart';
import 'package:lapse/core/database/database_helper.dart';
import 'package:lapse/core/domain/sync_status.dart';
import 'package:lapse/features/auth/application/auth_service.dart';
import 'package:lapse/features/cards/domain/due_rule.dart';
import 'package:lapse/features/cards/domain/flashcard.dart';
import 'package:lapse/features/decks/domain/deck.dart';
import 'package:lapse/features/decks/domain/deck_with_counts.dart';
import 'package:sqflite/sqflite.dart';

class DeckRepository {
  /// Totals over cards joined as `c`. [_sumDue] takes [DueRule.sqlArgs].
  static final _sumDue =
      'SUM(CASE WHEN c.${DatabaseConstants.colCardState} '
      '!= ${CardState.newCard.index} AND ${DueRule.sql('c')} '
      'THEN 1 ELSE 0 END)';
  static final _sumNew =
      'SUM(CASE WHEN c.${DatabaseConstants.colCardState} '
      '= ${CardState.newCard.index} THEN 1 ELSE 0 END)';

  final DatabaseHelper _dbHelper;
  final AuthService _authService;

  DeckRepository({DatabaseHelper? dbHelper, AuthService? authService})
    : _dbHelper = dbHelper ?? DatabaseHelper.instance,
      _authService = authService ?? AuthService();

  Future<Deck> create(Deck deck, {Transaction? txn}) async {
    final db = txn ?? await _dbHelper.database;
    final userId = deck.userId.isEmpty
        ? await _authService.getCurrentUserId()
        : deck.userId;
    final syncReady = deck.copyWith(
      syncStatus: SyncStatus.pending,
      userId: userId,
    );
    await db.insert(DatabaseConstants.tableDecks, syncReady.toMap());
    return syncReady;
  }

  Future<Deck?> getById(String deckId) async {
    final db = await _dbHelper.database;
    final rows = await db.query(
      DatabaseConstants.tableDecks,
      where:
          '${DatabaseConstants.colDeckId} = ? AND ${DatabaseConstants.colIsDeleted} = 0',
      whereArgs: [deckId],
    );
    if (rows.isEmpty) return null;
    return Deck.fromMap(rows.first);
  }

  Future<List<Deck>> getAll() async {
    final db = await _dbHelper.database;
    final rows = await db.query(
      DatabaseConstants.tableDecks,
      where: '${DatabaseConstants.colIsDeleted} = 0',
      orderBy: DatabaseConstants.colCreatedAt,
    );
    return rows.map(Deck.fromMap).toList();
  }

  Future<List<Deck>> getChildren(String parentId) async {
    final db = await _dbHelper.database;
    final rows = await db.query(
      DatabaseConstants.tableDecks,
      where:
          '${DatabaseConstants.colParentId} = ? AND ${DatabaseConstants.colIsDeleted} = 0',
      whereArgs: [parentId],
    );
    return rows.map(Deck.fromMap).toList();
  }

  /// Writes every column of [deck], so it must hold the stored row's current
  /// values. To rename a deck from an older copy, use [rename].
  Future<Deck> update(Deck deck) async {
    final db = await _dbHelper.database;
    final updated = deck.copyWith(
      updatedAt: DateTime.now(),
      syncStatus: SyncStatus.pending,
    );
    await db.update(
      DatabaseConstants.tableDecks,
      updated.toMap(),
      where: '${DatabaseConstants.colDeckId} = ?',
      whereArgs: [deck.deckId],
    );
    return updated;
  }

  /// Renames a deck and leaves its parent and everything else as stored,
  /// since the caller's copy of the deck may be out of date. Returns false,
  /// writing nothing, if the deck was deleted.
  Future<bool> rename(String deckId, String name) async {
    final db = await _dbHelper.database;
    final changed = await db.update(
      DatabaseConstants.tableDecks,
      {
        DatabaseConstants.colDeckName: name,
        DatabaseConstants.colUpdatedAt: DateTime.now()
            .toUtc()
            .toIso8601String(),
        DatabaseConstants.colSyncStatus: SyncStatus.pending.name,
      },
      where:
          '${DatabaseConstants.colDeckId} = ? AND ${DatabaseConstants.colIsDeleted} = 0',
      whereArgs: [deckId],
    );
    return changed > 0;
  }

  /// Returns [deckId] plus all descendant deck IDs via a single recursive CTE,
  /// or every deck's ID if it's null.
  Future<List<String>> getDescendantIds(String? deckId) async {
    final db = await _dbHelper.database;
    final rows = await db.rawQuery(
      '''
      WITH RECURSIVE descendants(${DatabaseConstants.colDeckId}) AS (
        SELECT ${DatabaseConstants.colDeckId}
          FROM ${DatabaseConstants.tableDecks}
         WHERE ${_treeRoots(deckId)}
           AND ${DatabaseConstants.colIsDeleted} = 0
        UNION ALL
        SELECT d.${DatabaseConstants.colDeckId}
          FROM ${DatabaseConstants.tableDecks} d
         INNER JOIN descendants dt
            ON d.${DatabaseConstants.colParentId} = dt.${DatabaseConstants.colDeckId}
         WHERE d.${DatabaseConstants.colIsDeleted} = 0
      )
      SELECT ${DatabaseConstants.colDeckId} FROM descendants
    ''',
      [?deckId],
    );
    return rows.map((r) => r[DatabaseConstants.colDeckId] as String).toList();
  }

  /// Where a walk down the deck tree starts: at [deckId], taken as a query
  /// argument, or at every top-level deck if it's null.
  static String _treeRoots(String? deckId) => deckId != null
      ? '${DatabaseConstants.colDeckId} = ?'
      : '${DatabaseConstants.colParentId} IS NULL';

  /// Returns only root-level (no parent) decks, ordered by creation date.
  Future<List<Deck>> getRootDecks() async {
    final db = await _dbHelper.database;
    final rows = await db.query(
      DatabaseConstants.tableDecks,
      where:
          '${DatabaseConstants.colParentId} IS NULL AND ${DatabaseConstants.colIsDeleted} = 0',
      orderBy: DatabaseConstants.colCreatedAt,
    );
    return rows.map(Deck.fromMap).toList();
  }

  /// Walks parentId chain from [deckId] up to root, returns list ordered root-first.
  Future<List<Deck>> getAncestors(String deckId) async {
    final ancestors = <Deck>[];
    var current = await getById(deckId);
    while (current != null && current.parentId != null) {
      final parent = await getById(current.parentId!);
      if (parent == null) break;
      ancestors.insert(0, parent);
      current = parent;
    }
    return ancestors;
  }

  /// Returns true if a non-deleted deck with [name] exists at the same
  /// parent level. Use [excludeDeckId] to skip self when editing.
  Future<bool> nameExistsAtLevel({
    required String name,
    String? parentId,
    String? excludeDeckId,
  }) async {
    final db = await _dbHelper.database;
    final whereParts = <String>[
      '${DatabaseConstants.colIsDeleted} = 0',
      'LOWER(${DatabaseConstants.colDeckName}) = LOWER(?)',
    ];
    final whereArgs = <Object>[name];

    if (parentId != null) {
      whereParts.add('${DatabaseConstants.colParentId} = ?');
      whereArgs.add(parentId);
    } else {
      whereParts.add('${DatabaseConstants.colParentId} IS NULL');
    }

    if (excludeDeckId != null) {
      whereParts.add('${DatabaseConstants.colDeckId} != ?');
      whereArgs.add(excludeDeckId);
    }

    final rows = await db.query(
      DatabaseConstants.tableDecks,
      where: whereParts.join(' AND '),
      whereArgs: whereArgs,
      limit: 1,
    );
    return rows.isNotEmpty;
  }

  /// Returns decks at the given tree level with aggregated card counts
  /// across all descendants in a single recursive query.
  /// Pass [parentId] = null for root decks, or a deck ID for its children.
  Future<List<DeckWithCounts>> getDecksWithCounts({String? parentId}) async {
    final db = await _dbHelper.database;
    final dueArgs = DueRule(DateTime.now()).sqlArgs;

    final parentCondition = parentId != null
        ? '${DatabaseConstants.colParentId} = ?'
        : '${DatabaseConstants.colParentId} IS NULL';
    final args = [?parentId, ...dueArgs];

    final rows = await db.rawQuery('''
      WITH RECURSIVE
        anchor_decks(${DatabaseConstants.colDeckId}) AS (
          SELECT ${DatabaseConstants.colDeckId}
          FROM ${DatabaseConstants.tableDecks}
          WHERE $parentCondition AND ${DatabaseConstants.colIsDeleted} = 0
        ),
        descendants(anchor_id, ${DatabaseConstants.colDeckId}) AS (
          SELECT ${DatabaseConstants.colDeckId}, ${DatabaseConstants.colDeckId}
          FROM anchor_decks
          UNION ALL
          SELECT dt.anchor_id, d.${DatabaseConstants.colDeckId}
          FROM ${DatabaseConstants.tableDecks} d
          INNER JOIN descendants dt
            ON d.${DatabaseConstants.colParentId} = dt.${DatabaseConstants.colDeckId}
          WHERE d.${DatabaseConstants.colIsDeleted} = 0
        )
      SELECT
        d.*,
        COALESCE(agg.card_count, 0) AS card_count,
        COALESCE(agg.due_count, 0) AS due_count,
        COALESCE(agg.new_count, 0) AS new_count,
        agg.next_due
      FROM anchor_decks a
      INNER JOIN ${DatabaseConstants.tableDecks} d
        ON d.${DatabaseConstants.colDeckId} = a.${DatabaseConstants.colDeckId}
      LEFT JOIN (
        SELECT
          dt.anchor_id,
          COUNT(c.${DatabaseConstants.colCardId}) AS card_count,
          $_sumDue AS due_count,
          $_sumNew AS new_count,
          MIN(CASE WHEN c.${DatabaseConstants.colCardState}
            != ${CardState.newCard.index}
            THEN c.${DatabaseConstants.colDueDate} END) AS next_due
        FROM descendants dt
        LEFT JOIN ${DatabaseConstants.tableCards} c
          ON c.${DatabaseConstants.colDeckId} = dt.${DatabaseConstants.colDeckId}
          AND c.${DatabaseConstants.colIsDeleted} = 0
        GROUP BY dt.anchor_id
      ) agg ON d.${DatabaseConstants.colDeckId} = agg.anchor_id
      ORDER BY d.${DatabaseConstants.colCreatedAt}
    ''', args);

    return rows
        .map(
          (row) => DeckWithCounts(
            deck: Deck.fromMap(row),
            cardCount: row['card_count'] as int,
            dueCount: row['due_count'] as int,
            newCount: row['new_count'] as int,
            nextDue: switch (row['next_due']) {
              final String date => DateTime.parse(date),
              _ => null,
            },
          ),
        )
        .toList();
  }

  /// Returns the card counts of [deckId], all its descendants included, or of
  /// every deck if it's null, in a single recursive query. Cards that were
  /// never studied count as new, not as due.
  Future<({int cardCount, int dueCount, int newCount})> getAggregatedCounts(
    String? deckId,
  ) async {
    final db = await _dbHelper.database;
    final dueArgs = DueRule(DateTime.now()).sqlArgs;

    final rows = await db.rawQuery(
      '''
      WITH RECURSIVE descendants(${DatabaseConstants.colDeckId}) AS (
        SELECT ${DatabaseConstants.colDeckId}
        FROM ${DatabaseConstants.tableDecks}
        WHERE ${_treeRoots(deckId)} AND ${DatabaseConstants.colIsDeleted} = 0
        UNION ALL
        SELECT d.${DatabaseConstants.colDeckId}
        FROM ${DatabaseConstants.tableDecks} d
        INNER JOIN descendants dt
          ON d.${DatabaseConstants.colParentId} = dt.${DatabaseConstants.colDeckId}
        WHERE d.${DatabaseConstants.colIsDeleted} = 0
      )
      SELECT
        COUNT(c.${DatabaseConstants.colCardId}) AS card_count,
        COALESCE($_sumDue, 0) AS due_count,
        COALESCE($_sumNew, 0) AS new_count
      FROM descendants dt
      LEFT JOIN ${DatabaseConstants.tableCards} c
        ON c.${DatabaseConstants.colDeckId} = dt.${DatabaseConstants.colDeckId}
        AND c.${DatabaseConstants.colIsDeleted} = 0
    ''',
      [?deckId, ...dueArgs],
    );

    final row = rows.first;
    return (
      cardCount: row['card_count'] as int,
      dueCount: row['due_count'] as int,
      newCount: row['new_count'] as int,
    );
  }

  /// Returns all decks with pending sync status.
  Future<List<Deck>> getUnsynced() async {
    final db = await _dbHelper.database;
    final rows = await db.query(
      DatabaseConstants.tableDecks,
      where: '${DatabaseConstants.colSyncStatus} = ?',
      whereArgs: [SyncStatus.pending.name],
    );
    return rows.map(Deck.fromMap).toList();
  }

  /// Marks the given decks as synced, guarded by [updated_at] to prevent
  /// a TOCTOU race: if a row was modified between push and markSynced,
  /// the guard ensures it stays pending for the next sync cycle.
  Future<void> markSynced(Map<String, String> idToUpdatedAt) async {
    if (idToUpdatedAt.isEmpty) return;
    final db = await _dbHelper.database;
    await db.transaction((txn) async {
      for (final entry in idToUpdatedAt.entries) {
        await txn.update(
          DatabaseConstants.tableDecks,
          {DatabaseConstants.colSyncStatus: SyncStatus.synced.name},
          where:
              '${DatabaseConstants.colDeckId} = ? AND ${DatabaseConstants.colUpdatedAt} = ?',
          whereArgs: [entry.key, entry.value],
        );
      }
    });
  }

  /// Soft-deletes [deckId], all descendant decks, and all their cards
  /// in a single transaction.
  Future<void> delete(String deckId) async {
    final allIds = await getDescendantIds(deckId);
    final db = await _dbHelper.database;
    final now = DateTime.now().toUtc().toIso8601String();
    final deletedFields = {
      DatabaseConstants.colIsDeleted: 1,
      DatabaseConstants.colUpdatedAt: now,
      DatabaseConstants.colSyncStatus: SyncStatus.pending.name,
    };
    final placeholders = List.filled(allIds.length, '?').join(', ');

    await db.transaction((txn) async {
      await txn.update(
        DatabaseConstants.tableDecks,
        deletedFields,
        where: '${DatabaseConstants.colDeckId} IN ($placeholders)',
        whereArgs: allIds,
      );
      await txn.update(
        DatabaseConstants.tableCards,
        deletedFields,
        where: '${DatabaseConstants.colDeckId} IN ($placeholders)',
        whereArgs: allIds,
      );
    });
  }

  /// The non-deleted deck named [name] directly under [parentId] (the root
  /// when null), or null if there's none. Pass [txn] to read inside a
  /// caller's transaction.
  Future<Deck?> findChild(
    String name, {
    String? parentId,
    Transaction? txn,
  }) async {
    final db = txn ?? await _dbHelper.database;
    final rows = await db.query(
      DatabaseConstants.tableDecks,
      where:
          '${DatabaseConstants.colDeckName} = ? AND '
          '${DatabaseConstants.colParentId} ${parentId == null ? 'IS NULL' : '= ?'} AND '
          '${DatabaseConstants.colIsDeleted} = 0',
      whereArgs: [name, ?parentId],
    );
    return rows.isEmpty ? null : Deck.fromMap(rows.first);
  }

  /// Finds a deck by its full path (e.g., "Parent::Child::Grandchild").
  /// Creates the deck hierarchy if it doesn't exist.
  ///
  /// When [parentId] is provided, the first path segment is created under
  /// that deck instead of at the root. Pass [txn] to run inside a caller's
  /// transaction; otherwise the lookup runs in its own.
  Future<Deck> getOrCreateByPath(
    String path, {
    String? parentId,
    Transaction? txn,
  }) async {
    final segments = path.split('::');
    if (path.trim().isEmpty) throw ArgumentError('Path cannot be empty');

    if (txn == null) {
      final db = await _dbHelper.database;
      return db.transaction(
        (txn) => getOrCreateByPath(path, parentId: parentId, txn: txn),
      );
    }

    Future<Deck> getOrCreate(String name, String? deckParentId) async =>
        await findChild(name, parentId: deckParentId, txn: txn) ??
        await create(
          Deck.create(deckName: name, parentId: deckParentId),
          txn: txn,
        );

    var current = await getOrCreate(segments[0], parentId);
    for (final segment in segments.skip(1)) {
      current = await getOrCreate(segment, current.deckId);
    }
    return current;
  }
}
