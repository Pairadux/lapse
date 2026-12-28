import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

import '../domain/sync_status.dart';
import '../sync/sync_pull_service.dart';
import 'database_constants.dart';

/// Singleton helper that owns the app's SQLite [Database] connection.
class DatabaseHelper {
  final String _dbName;
  final bool _forTesting;

  DatabaseHelper._({String? dbName})
    : _dbName = dbName ?? DatabaseConstants.databaseName,
      _forTesting = false;
  static final DatabaseHelper instance = DatabaseHelper._();

  /// Creates an independent instance with its own DB file for testing.
  /// Bypasses [getApplicationSupportDirectory] so tests run without
  /// a Flutter engine.
  @visibleForTesting
  DatabaseHelper.forTesting({String dbName = 'test.db'})
    : _dbName = dbName,
      _forTesting = true;

  Database? _database;

  /// Returns the open database, creating it on first access.
  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  /// On Android, [getDatabasesPath] returns the standard app database
  /// directory. On iOS and desktop, [getApplicationSupportDirectory] returns
  /// the platform-idiomatic location (Library/Application Support on
  /// iOS/macOS, ~/.local/share on Linux, %APPDATA% on Windows). The desktop
  /// FFI backend's [getDatabasesPath] returns "." (the CWD), which is
  /// unwritable for packaged installs.
  Future<Database> _initDatabase() async {
    final String dbPath;
    if (_forTesting || Platform.isAndroid) {
      dbPath = await getDatabasesPath();
    } else {
      final dir = await getApplicationSupportDirectory();
      dbPath = dir.path;
    }
    final path = join(dbPath, _dbName);
    return openDatabase(
      path,
      version: DatabaseConstants.databaseVersion,
      onConfigure: _onConfigure,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  /// Enables FK enforcement for every new connection.
  Future<void> _onConfigure(Database db) async {
    await db.execute('PRAGMA foreign_keys = ON');
  }

  /// Runs all v1 DDL from [DatabaseConstants.createStatements].
  Future<void> _onCreate(Database db, int version) async {
    final batch = db.batch();
    for (final sql in DatabaseConstants.createStatements) {
      batch.execute(sql);
    }
    await batch.commit(noResult: true);
  }

  /// Sequential migration loop for future schema versions.
  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    for (var version = oldVersion + 1; version <= newVersion; version++) {
      switch (version) {
        case 2:
          await _migrateV2(db);
          break;
        case 3:
          await _migrateV3(db);
          break;
        case 4:
          await _migrateV4(db);
          break;
        case 5:
          await _migrateV5(db);
          break;
        case 6:
          await _migrateV6(db);
          break;
        case 7:
          await _migrateV7(db);
          break;
        case 8:
          await _migrateV8(db);
          break;
        case 9:
          await _migrateV9(db);
          break;
        default:
          break;
      }
    }
  }

  /// v2: Add step column to cards table for FSRS learning step tracking.
  Future<void> _migrateV2(Database db) async {
    final columns = await db.rawQuery(
      'PRAGMA table_info(${DatabaseConstants.tableCards})',
    );
    final hasStep = columns.any(
      (col) => col['name'] == DatabaseConstants.colStep,
    );
    if (!hasStep) {
      await db.execute(
        'ALTER TABLE ${DatabaseConstants.tableCards} ADD COLUMN ${DatabaseConstants.colStep} INTEGER',
      );
    }
  }

  /// v3: Add sync_status and user_id columns to all tables.
  /// Decks already has user_id from v1, so only sync_status is added there.
  Future<void> _migrateV3(Database db) async {
    // decks — user_id already exists from v1 schema, only add sync_status
    await db.execute(
      "ALTER TABLE ${DatabaseConstants.tableDecks} ADD COLUMN ${DatabaseConstants.colSyncStatus} TEXT NOT NULL DEFAULT 'synced'",
    );

    // cards
    await db.execute(
      "ALTER TABLE ${DatabaseConstants.tableCards} ADD COLUMN ${DatabaseConstants.colUserId} TEXT NOT NULL DEFAULT ''",
    );
    await db.execute(
      "ALTER TABLE ${DatabaseConstants.tableCards} ADD COLUMN ${DatabaseConstants.colSyncStatus} TEXT NOT NULL DEFAULT 'synced'",
    );

    // reviews
    await db.execute(
      "ALTER TABLE ${DatabaseConstants.tableReviews} ADD COLUMN ${DatabaseConstants.colUserId} TEXT",
    );
    await db.execute(
      "ALTER TABLE ${DatabaseConstants.tableReviews} ADD COLUMN ${DatabaseConstants.colSyncStatus} TEXT NOT NULL DEFAULT 'synced'",
    );

    // partial indexes — only index non-synced rows for efficient sync queries
    await db.execute(DatabaseConstants.createIndexDecksSyncStatus);
    await db.execute(DatabaseConstants.createIndexCardsSyncStatus);
    await db.execute(DatabaseConstants.createIndexReviewsSyncStatus);
  }

  /// v4: Replace reviews auto-increment integer PK with UUID text PK.
  /// Existing rows get a generated UUID; the column is renamed from
  /// `id` to `review_id` to match the deck_id/card_id convention.
  Future<void> _migrateV4(Database db) async {
    const uuid = Uuid();

    // Create the new table with UUID primary key
    await db.execute('''
      CREATE TABLE reviews_v2 (
        ${DatabaseConstants.colReviewId}      TEXT PRIMARY KEY,
        ${DatabaseConstants.colCardId}        TEXT NOT NULL REFERENCES ${DatabaseConstants.tableCards}(${DatabaseConstants.colCardId}) ON DELETE CASCADE,
        ${DatabaseConstants.colReviewedAt}    TEXT NOT NULL,
        ${DatabaseConstants.colRating}        INTEGER NOT NULL,
        ${DatabaseConstants.colScheduledDays} INTEGER NOT NULL,
        ${DatabaseConstants.colElapsedDays}   INTEGER NOT NULL,
        ${DatabaseConstants.colState}         INTEGER NOT NULL,
        ${DatabaseConstants.colUserId}        TEXT,
        ${DatabaseConstants.colSyncStatus}    TEXT NOT NULL DEFAULT 'synced'
      )
    ''');

    // Copy existing rows, generating a UUID for each
    final rows = await db.query(DatabaseConstants.tableReviews);
    if (rows.isNotEmpty) {
      final batch = db.batch();
      for (final row in rows) {
        batch.insert('reviews_v2', {
          DatabaseConstants.colReviewId: uuid.v4(),
          DatabaseConstants.colCardId: row[DatabaseConstants.colCardId],
          DatabaseConstants.colReviewedAt: row[DatabaseConstants.colReviewedAt],
          DatabaseConstants.colRating: row[DatabaseConstants.colRating],
          DatabaseConstants.colScheduledDays:
              row[DatabaseConstants.colScheduledDays],
          DatabaseConstants.colElapsedDays:
              row[DatabaseConstants.colElapsedDays],
          DatabaseConstants.colState: row[DatabaseConstants.colState],
          DatabaseConstants.colUserId: row[DatabaseConstants.colUserId],
          DatabaseConstants.colSyncStatus: row[DatabaseConstants.colSyncStatus],
        });
      }
      await batch.commit(noResult: true);
    }

    // Swap tables
    await db.execute('DROP TABLE ${DatabaseConstants.tableReviews}');
    await db.execute(
      'ALTER TABLE reviews_v2 RENAME TO ${DatabaseConstants.tableReviews}',
    );

    // Recreate indexes
    await db.execute(DatabaseConstants.createIndexReviewsCardId);
    await db.execute(DatabaseConstants.createIndexReviewsReviewedAt);
    await db.execute(DatabaseConstants.createIndexReviewsSyncStatus);
  }

  /// v5: Add review_session_summary table for persistent session tracking.
  Future<void> _migrateV5(Database db) async {
    await db.execute(DatabaseConstants.createReviewSessionSummaryTable);
    await db.execute(DatabaseConstants.createIndexSessionSummaryUserId);
    await db.execute(DatabaseConstants.createIndexSessionSummaryUserDate);
    await db.execute(DatabaseConstants.createIndexSessionSummarySyncStatus);
  }

  /// v6: Correct reviews written by app versions up to 0.6.0, which stored
  /// the rating's enum index (0–3) instead of its 1–4 value and `reviewed_at`
  /// as local time without an offset. Every review is rewritten and marked
  /// pending so the corrected history re-uploads. No schema change.
  Future<void> _migrateV6(Database db) async {
    final rows = await db.query(
      DatabaseConstants.tableReviews,
      columns: [
        DatabaseConstants.colReviewId,
        DatabaseConstants.colRating,
        DatabaseConstants.colReviewedAt,
      ],
    );
    final batch = db.batch();
    for (final row in rows) {
      // Offset-less strings parse as local time; ones pulled from the server
      // carry an offset and parse as UTC. Either way, store canonical UTC.
      final reviewedAt = DateTime.parse(
        row[DatabaseConstants.colReviewedAt] as String,
      ).toUtc();
      batch.update(
        DatabaseConstants.tableReviews,
        {
          DatabaseConstants.colRating:
              (row[DatabaseConstants.colRating] as int) + 1,
          DatabaseConstants.colReviewedAt: reviewedAt.toIso8601String(),
          DatabaseConstants.colSyncStatus: SyncStatus.pending.name,
        },
        where: '${DatabaseConstants.colReviewId} = ?',
        whereArgs: [row[DatabaseConstants.colReviewId]],
      );
    }
    await batch.commit(noResult: true);
  }

  /// v7: Add the sync_rejections table, which records why the server refused
  /// a row (see `SyncStatus.rejected`).
  Future<void> _migrateV7(Database db) async {
    await db.execute(DatabaseConstants.createSyncRejectionsTable);
  }

  /// v8: Correct reviews written by earlier versions, which stored the card's
  /// state after the rating instead of before it, and intervals one day short
  /// (a second clock reading turned 18 days into 17.99999). No schema change.
  ///
  /// Each review's state becomes the one the card's previous review left it
  /// in, or new for its first. Only ratings that left the card in review were
  /// scheduled in days; learning steps are minutes, so their 0 is right.
  Future<void> _migrateV8(Database db) async {
    // Values of card states as stored in v7.
    const newCard = 0;
    const review = 2;

    final rows = await db.query(
      DatabaseConstants.tableReviews,
      columns: [
        DatabaseConstants.colReviewId,
        DatabaseConstants.colCardId,
        DatabaseConstants.colScheduledDays,
        DatabaseConstants.colState,
      ],
      orderBy:
          '${DatabaseConstants.colCardId}, ${DatabaseConstants.colReviewedAt}',
    );
    final batch = db.batch();
    String? previousCardId;
    var stateBefore = newCard;
    for (final row in rows) {
      final cardId = row[DatabaseConstants.colCardId] as String;
      if (cardId != previousCardId) stateBefore = newCard;
      final stateAfter = row[DatabaseConstants.colState] as int;
      final storedDays = row[DatabaseConstants.colScheduledDays] as int;
      batch.update(
        DatabaseConstants.tableReviews,
        {
          DatabaseConstants.colState: stateBefore,
          DatabaseConstants.colScheduledDays: stateAfter == review
              ? storedDays + 1
              : storedDays,
        },
        where: '${DatabaseConstants.colReviewId} = ?',
        whereArgs: [row[DatabaseConstants.colReviewId]],
      );
      previousCardId = cardId;
      stateBefore = stateAfter;
    }
    await batch.commit(noResult: true);
  }

  /// v9: Add tags to cards. Earlier versions dropped the column from what they
  /// pulled, so the next sync downloads everything again to fill it in.
  Future<void> _migrateV9(Database db) async {
    await db.execute(
      'ALTER TABLE ${DatabaseConstants.tableCards} '
      "ADD COLUMN ${DatabaseConstants.colTags} TEXT NOT NULL DEFAULT '[]'",
    );
    await SyncPullService.resetLastPullTimestamp();
  }

  /// Purges soft-deleted rows older than 7 days that are safe to remove.
  ///
  /// Rows with `sync_status = 'pending'` and a non-empty `user_id` are never
  /// purged — they still need to push the deletion tombstone to the server.
  /// Rejected rows are purged: the server refuses them, so their tombstone
  /// can never sync.
  Future<void> purgeTombstones() async {
    final db = await database;
    final cutoff = DateTime.now()
        .subtract(const Duration(days: 7))
        .toUtc()
        .toIso8601String();

    await db.transaction((txn) async {
      // Purge cards first (safe — no dependents).
      var deleted = await txn.rawDelete(
        '''DELETE FROM ${DatabaseConstants.tableCards}
           WHERE ${DatabaseConstants.colIsDeleted} = 1
             AND ${DatabaseConstants.colUpdatedAt} < ?
             AND (${DatabaseConstants.colSyncStatus} IN ('synced', 'rejected')
                  OR ${DatabaseConstants.colUserId} = '')''',
        [cutoff],
      );
      if (deleted > 0) {
        debugPrint('[Tombstone] Purged $deleted rows from cards');
      }

      // Purge decks only when no child cards would be cascade-deleted.
      // A deck with pending (unsynced) cards must wait.
      deleted = await txn.rawDelete(
        '''DELETE FROM ${DatabaseConstants.tableDecks}
           WHERE ${DatabaseConstants.colIsDeleted} = 1
             AND ${DatabaseConstants.colUpdatedAt} < ?
             AND (${DatabaseConstants.colSyncStatus} IN ('synced', 'rejected')
                  OR ${DatabaseConstants.colUserId} = '')
             AND ${DatabaseConstants.colDeckId} NOT IN (
               SELECT ${DatabaseConstants.colDeckId}
               FROM ${DatabaseConstants.tableCards}
               WHERE ${DatabaseConstants.colSyncStatus} = 'pending'
                 AND ${DatabaseConstants.colUserId} != ''
             )''',
        [cutoff],
      );
      if (deleted > 0) {
        debugPrint('[Tombstone] Purged $deleted rows from decks');
      }
    });
  }

  /// Deletes all rows from every table, preserving the schema.
  Future<void> clearAllData() async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete(DatabaseConstants.tableReviews);
      await txn.delete(DatabaseConstants.tableReviewSessionSummary);
      await txn.delete(DatabaseConstants.tableCards);
      await txn.delete(DatabaseConstants.tableDecks);
      await txn.delete(DatabaseConstants.tableSyncRejections);
    });
  }

  /// Closes the database and resets the cached reference.
  /// Primarily used for test teardown.
  Future<void> close() async {
    await _database?.close();
    _database = null;
  }
}
