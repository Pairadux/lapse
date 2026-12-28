import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:lapse/core/database/database_helper.dart';
import 'package:lapse/core/database/database_constants.dart';
import 'package:lapse/features/cards/data/card_repository.dart';

/// The cards table before v9 added tags, for databases of older versions.
const _cardsTableV8 = '''
  CREATE TABLE cards (
    card_id        TEXT PRIMARY KEY,
    deck_id        TEXT NOT NULL REFERENCES decks(deck_id) ON DELETE CASCADE,
    front          TEXT NOT NULL,
    back           TEXT NOT NULL,
    created_at     TEXT NOT NULL,
    updated_at     TEXT NOT NULL,
    is_deleted     INTEGER NOT NULL DEFAULT 0,
    due_date       TEXT NOT NULL,
    stability      REAL NOT NULL DEFAULT 0.0,
    difficulty     REAL NOT NULL DEFAULT 0.0,
    elapsed_days   INTEGER NOT NULL DEFAULT 0,
    scheduled_days INTEGER NOT NULL DEFAULT 0,
    reps           INTEGER NOT NULL DEFAULT 0,
    lapses         INTEGER NOT NULL DEFAULT 0,
    last_review    TEXT,
    card_state     INTEGER NOT NULL DEFAULT 0,
    step           INTEGER,
    user_id        TEXT NOT NULL,
    sync_status    TEXT NOT NULL DEFAULT 'synced'
  )
''';

/// Everything a v7 or v8 database holds; v8 changed no tables.
final _createStatementsV8 = [
  for (final sql in DatabaseConstants.createStatements)
    sql == DatabaseConstants.createCardsTable ? _cardsTableV8 : sql,
];

void main() {
  // Use FFI-backed sqflite so tests run on desktop without a real device.
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late DatabaseHelper helper;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    helper = DatabaseHelper.forTesting(dbName: 'test_db_helper.db');
  });

  tearDown(() async {
    await helper.close();
    final dbPath = await getDatabasesPath();
    await deleteDatabase(join(dbPath, 'test_db_helper.db'));
  });

  test('database opens successfully', () async {
    final db = await helper.database;
    expect(db.isOpen, isTrue);
  });

  test('all 5 tables exist', () async {
    final db = await helper.database;
    final tables = await db.rawQuery(
      "SELECT name FROM sqlite_master WHERE type = 'table' AND name NOT LIKE 'sqlite_%' AND name NOT LIKE 'android_%'",
    );
    final names = tables.map((r) => r['name'] as String).toSet();

    expect(
      names,
      containsAll([
        'decks',
        'cards',
        'reviews',
        'review_session_summary',
        'sync_rejections',
      ]),
    );
  });

  test('all 12 indexes exist', () async {
    final db = await helper.database;
    final indexes = await db.rawQuery(
      "SELECT name FROM sqlite_master WHERE type = 'index' AND name LIKE 'idx_%'",
    );
    final names = indexes.map((r) => r['name'] as String).toSet();

    expect(
      names,
      containsAll([
        'idx_decks_parent_id',
        'idx_decks_user_id',
        'idx_decks_sync_status',
        'idx_cards_due_date',
        'idx_cards_deck_due',
        'idx_cards_sync_status',
        'idx_reviews_card_id',
        'idx_reviews_reviewed_at',
        'idx_reviews_sync_status',
        'idx_session_summary_user_id',
        'idx_session_summary_user_date',
        'idx_session_summary_sync_status',
      ]),
    );
  });

  test('foreign keys are enforced', () async {
    final db = await helper.database;
    final result = await db.rawQuery('PRAGMA foreign_keys');
    expect(result.first.values.first, 1);
  });

  group('round-trip insert/read', () {
    test('decks', () async {
      final db = await helper.database;
      final now = DateTime.now().toUtc().toIso8601String();

      await db.insert(DatabaseConstants.tableDecks, {
        DatabaseConstants.colDeckId: 'deck-1',
        DatabaseConstants.colDeckName: 'Test Deck',
        DatabaseConstants.colUserId: 'user-1',
        DatabaseConstants.colCreatedAt: now,
        DatabaseConstants.colUpdatedAt: now,
      });

      final rows = await db.query(DatabaseConstants.tableDecks);
      expect(rows, hasLength(1));
      expect(rows.first[DatabaseConstants.colDeckName], 'Test Deck');
      expect(rows.first[DatabaseConstants.colParentId], isNull);
      expect(rows.first[DatabaseConstants.colIsDeleted], 0);
    });

    test('cards', () async {
      final db = await helper.database;
      final now = DateTime.now().toUtc().toIso8601String();

      // Insert parent deck first (FK).
      await db.insert(DatabaseConstants.tableDecks, {
        DatabaseConstants.colDeckId: 'deck-1',
        DatabaseConstants.colDeckName: 'Deck',
        DatabaseConstants.colUserId: 'user-1',
        DatabaseConstants.colCreatedAt: now,
        DatabaseConstants.colUpdatedAt: now,
      });

      await db.insert(DatabaseConstants.tableCards, {
        DatabaseConstants.colCardId: 'card-1',
        DatabaseConstants.colDeckId: 'deck-1',
        DatabaseConstants.colUserId: 'user-1',
        DatabaseConstants.colFront: 'Q',
        DatabaseConstants.colBack: 'A',
        DatabaseConstants.colCreatedAt: now,
        DatabaseConstants.colUpdatedAt: now,
        DatabaseConstants.colDueDate: now,
      });

      final rows = await db.query(DatabaseConstants.tableCards);
      expect(rows, hasLength(1));
      expect(rows.first[DatabaseConstants.colFront], 'Q');
      expect(rows.first[DatabaseConstants.colStability], 0.0);
      expect(rows.first[DatabaseConstants.colCardState], 0);
    });

    test('reviews', () async {
      final db = await helper.database;
      final now = DateTime.now().toUtc().toIso8601String();

      await db.insert(DatabaseConstants.tableDecks, {
        DatabaseConstants.colDeckId: 'deck-1',
        DatabaseConstants.colDeckName: 'Deck',
        DatabaseConstants.colUserId: 'user-1',
        DatabaseConstants.colCreatedAt: now,
        DatabaseConstants.colUpdatedAt: now,
      });
      await db.insert(DatabaseConstants.tableCards, {
        DatabaseConstants.colCardId: 'card-1',
        DatabaseConstants.colDeckId: 'deck-1',
        DatabaseConstants.colUserId: 'user-1',
        DatabaseConstants.colFront: 'Q',
        DatabaseConstants.colBack: 'A',
        DatabaseConstants.colCreatedAt: now,
        DatabaseConstants.colUpdatedAt: now,
        DatabaseConstants.colDueDate: now,
      });

      await db.insert(DatabaseConstants.tableReviews, {
        DatabaseConstants.colReviewId: 'review-1',
        DatabaseConstants.colCardId: 'card-1',
        DatabaseConstants.colReviewedAt: now,
        DatabaseConstants.colRating: 3,
        DatabaseConstants.colScheduledDays: 1,
        DatabaseConstants.colElapsedDays: 0,
        DatabaseConstants.colState: 0,
      });

      final rows = await db.query(DatabaseConstants.tableReviews);
      expect(rows, hasLength(1));
      expect(rows.first[DatabaseConstants.colRating], 3);
      expect(rows.first[DatabaseConstants.colReviewId], 'review-1');
    });
  });

  test('FK violation throws on invalid deck_id', () async {
    final db = await helper.database;
    final now = DateTime.now().toUtc().toIso8601String();

    expect(
      () => db.insert(DatabaseConstants.tableCards, {
        DatabaseConstants.colCardId: 'card-orphan',
        DatabaseConstants.colDeckId: 'nonexistent-deck',
        DatabaseConstants.colUserId: 'user-1',
        DatabaseConstants.colFront: 'Q',
        DatabaseConstants.colBack: 'A',
        DatabaseConstants.colCreatedAt: now,
        DatabaseConstants.colUpdatedAt: now,
        DatabaseConstants.colDueDate: now,
      }),
      throwsA(isA<DatabaseException>()),
    );
  });

  test('CASCADE delete: removing deck removes its cards', () async {
    final db = await helper.database;
    final now = DateTime.now().toUtc().toIso8601String();

    await db.insert(DatabaseConstants.tableDecks, {
      DatabaseConstants.colDeckId: 'deck-1',
      DatabaseConstants.colDeckName: 'Deck',
      DatabaseConstants.colUserId: 'user-1',
      DatabaseConstants.colCreatedAt: now,
      DatabaseConstants.colUpdatedAt: now,
    });
    await db.insert(DatabaseConstants.tableCards, {
      DatabaseConstants.colCardId: 'card-1',
      DatabaseConstants.colDeckId: 'deck-1',
      DatabaseConstants.colUserId: 'user-1',
      DatabaseConstants.colFront: 'Q',
      DatabaseConstants.colBack: 'A',
      DatabaseConstants.colCreatedAt: now,
      DatabaseConstants.colUpdatedAt: now,
      DatabaseConstants.colDueDate: now,
    });

    // Verify card exists.
    expect(await db.query(DatabaseConstants.tableCards), hasLength(1));

    // Delete the deck.
    await db.delete(
      DatabaseConstants.tableDecks,
      where: '${DatabaseConstants.colDeckId} = ?',
      whereArgs: ['deck-1'],
    );

    // Card should be cascade-deleted.
    expect(await db.query(DatabaseConstants.tableCards), isEmpty);
  });

  test('soft delete filtering works via WHERE clause', () async {
    final db = await helper.database;
    final now = DateTime.now().toUtc().toIso8601String();

    await db.insert(DatabaseConstants.tableDecks, {
      DatabaseConstants.colDeckId: 'deck-active',
      DatabaseConstants.colDeckName: 'Active',
      DatabaseConstants.colUserId: 'user-1',
      DatabaseConstants.colCreatedAt: now,
      DatabaseConstants.colUpdatedAt: now,
      DatabaseConstants.colIsDeleted: 0,
    });
    await db.insert(DatabaseConstants.tableDecks, {
      DatabaseConstants.colDeckId: 'deck-deleted',
      DatabaseConstants.colDeckName: 'Deleted',
      DatabaseConstants.colUserId: 'user-1',
      DatabaseConstants.colCreatedAt: now,
      DatabaseConstants.colUpdatedAt: now,
      DatabaseConstants.colIsDeleted: 1,
    });

    final active = await db.query(
      DatabaseConstants.tableDecks,
      where: '${DatabaseConstants.colIsDeleted} = 0',
    );
    expect(active, hasLength(1));
    expect(active.first[DatabaseConstants.colDeckId], 'deck-active');

    // Unfiltered query returns both.
    final all = await db.query(DatabaseConstants.tableDecks);
    expect(all, hasLength(2));
  });

  test(
    'purgeTombstones removes old rejected deletions but keeps pending ones',
    () async {
      final db = await helper.database;
      final old = DateTime.now()
          .subtract(const Duration(days: 8))
          .toUtc()
          .toIso8601String();
      await db.insert(DatabaseConstants.tableDecks, {
        DatabaseConstants.colDeckId: 'deck-1',
        DatabaseConstants.colDeckName: 'Deck',
        DatabaseConstants.colUserId: 'user-1',
        DatabaseConstants.colCreatedAt: old,
        DatabaseConstants.colUpdatedAt: old,
      });
      Map<String, Object?> deletedCard(String id, String status) => {
        DatabaseConstants.colCardId: id,
        DatabaseConstants.colDeckId: 'deck-1',
        DatabaseConstants.colUserId: 'user-1',
        DatabaseConstants.colFront: 'Q',
        DatabaseConstants.colBack: 'A',
        DatabaseConstants.colCreatedAt: old,
        DatabaseConstants.colUpdatedAt: old,
        DatabaseConstants.colDueDate: old,
        DatabaseConstants.colIsDeleted: 1,
        DatabaseConstants.colSyncStatus: status,
      };
      await db.insert(
        DatabaseConstants.tableCards,
        deletedCard('card-rejected', 'rejected'),
      );
      await db.insert(
        DatabaseConstants.tableCards,
        deletedCard('card-pending', 'pending'),
      );

      await helper.purgeTombstones();

      final left = await db.query(DatabaseConstants.tableCards);
      expect(left.map((r) => r[DatabaseConstants.colCardId]), ['card-pending']);
    },
  );

  group('v6 migration', () {
    const dbName = 'test_v6_migration.db';
    late String path;

    setUp(() async {
      path = join(await getDatabasesPath(), dbName);
      await deleteDatabase(path);
    });

    tearDown(() => deleteDatabase(path));

    test(
      'fixes old review ratings and timestamps and marks them pending',
      () async {
        final created = DateTime.utc(2026, 3, 1).toIso8601String();
        // Written by the old app: local time without an offset.
        final localReviewTime = DateTime(2026, 3, 1, 21, 30);

        // Apart from cards, these tables are unchanged since v5.
        final v5 = await openDatabase(
          path,
          version: 5,
          onCreate: (db, _) async {
            for (final sql in [
              DatabaseConstants.createDecksTable,
              _cardsTableV8,
              DatabaseConstants.createReviewsTable,
              DatabaseConstants.createReviewSessionSummaryTable,
            ]) {
              await db.execute(sql);
            }
          },
        );
        await v5.insert(DatabaseConstants.tableDecks, {
          DatabaseConstants.colDeckId: 'deck-1',
          DatabaseConstants.colDeckName: 'Deck',
          DatabaseConstants.colUserId: 'user-1',
          DatabaseConstants.colCreatedAt: created,
          DatabaseConstants.colUpdatedAt: created,
        });
        await v5.insert(DatabaseConstants.tableCards, {
          DatabaseConstants.colCardId: 'card-1',
          DatabaseConstants.colDeckId: 'deck-1',
          DatabaseConstants.colUserId: 'user-1',
          DatabaseConstants.colFront: 'Q',
          DatabaseConstants.colBack: 'A',
          DatabaseConstants.colCreatedAt: created,
          DatabaseConstants.colUpdatedAt: created,
          DatabaseConstants.colDueDate: created,
        });
        Map<String, Object?> oldReview(String id, int ratingIndex, String at) =>
            {
              DatabaseConstants.colReviewId: id,
              DatabaseConstants.colCardId: 'card-1',
              DatabaseConstants.colReviewedAt: at,
              DatabaseConstants.colRating: ratingIndex,
              DatabaseConstants.colScheduledDays: 1,
              DatabaseConstants.colElapsedDays: 0,
              DatabaseConstants.colState: 1,
              DatabaseConstants.colUserId: 'user-1',
              DatabaseConstants.colSyncStatus: 'synced',
            };
        // "Again" (index 0) written locally; "Easy" (index 3) pulled from the
        // server, where the timestamp already carries an offset.
        await v5.insert(
          DatabaseConstants.tableReviews,
          oldReview('r-again', 0, localReviewTime.toIso8601String()),
        );
        await v5.insert(
          DatabaseConstants.tableReviews,
          oldReview('r-easy', 3, '2026-03-01T12:00:00.000+00:00'),
        );
        await v5.close();

        final upgraded = DatabaseHelper.forTesting(dbName: dbName);
        final db = await upgraded.database;
        final rows = {
          for (final r in await db.query(DatabaseConstants.tableReviews))
            r[DatabaseConstants.colReviewId]: r,
        };
        await upgraded.close();

        expect(rows['r-again']![DatabaseConstants.colRating], 1);
        expect(
          rows['r-again']![DatabaseConstants.colReviewedAt],
          localReviewTime.toUtc().toIso8601String(),
        );
        expect(rows['r-easy']![DatabaseConstants.colRating], 4);
        expect(
          rows['r-easy']![DatabaseConstants.colReviewedAt],
          '2026-03-01T12:00:00.000Z',
        );
        for (final r in rows.values) {
          expect(r[DatabaseConstants.colSyncStatus], 'pending');
        }
      },
    );
  });

  test('v8 migration corrects the state and interval of old reviews', () async {
    const dbName = 'test_v8_migration.db';
    final path = join(await getDatabasesPath(), dbName);
    await deleteDatabase(path);
    addTearDown(() => deleteDatabase(path));

    final v7 = await openDatabase(
      path,
      version: 7,
      onCreate: (db, _) async {
        for (final sql in _createStatementsV8) {
          await db.execute(sql);
        }
      },
    );
    final now = DateTime.utc(2026, 5, 1).toIso8601String();
    await v7.insert(DatabaseConstants.tableDecks, {
      DatabaseConstants.colDeckId: 'deck-1',
      DatabaseConstants.colDeckName: 'Deck',
      DatabaseConstants.colUserId: '',
      DatabaseConstants.colCreatedAt: now,
      DatabaseConstants.colUpdatedAt: now,
    });
    for (final id in ['card-1', 'card-2']) {
      await v7.insert(DatabaseConstants.tableCards, {
        DatabaseConstants.colCardId: id,
        DatabaseConstants.colDeckId: 'deck-1',
        DatabaseConstants.colUserId: '',
        DatabaseConstants.colFront: 'Q',
        DatabaseConstants.colBack: 'A',
        DatabaseConstants.colCreatedAt: now,
        DatabaseConstants.colUpdatedAt: now,
        DatabaseConstants.colDueDate: now,
      });
    }

    // Each entry: review id, card, day, stored interval, state it left behind.
    // Inserted newest first, so the migration has to put them in order.
    const learning = 1, review = 2, relearning = 3;
    for (final (id, card, day, days, stateAfter) in [
      ('d', 'card-1', 25, 0, relearning),
      ('c', 'card-1', 4, 17, review),
      ('b', 'card-1', 3, 0, review),
      ('a', 'card-1', 2, 0, learning),
      ('e', 'card-2', 2, 15, review),
    ]) {
      await v7.insert(DatabaseConstants.tableReviews, {
        DatabaseConstants.colReviewId: id,
        DatabaseConstants.colCardId: card,
        DatabaseConstants.colReviewedAt: DateTime.utc(
          2026,
          5,
          day,
        ).toIso8601String(),
        DatabaseConstants.colRating: 3,
        DatabaseConstants.colScheduledDays: days,
        DatabaseConstants.colElapsedDays: 0,
        DatabaseConstants.colState: stateAfter,
        DatabaseConstants.colSyncStatus: 'pending',
      });
    }
    await v7.close();

    final upgraded = DatabaseHelper.forTesting(dbName: dbName);
    final rows = await (await upgraded.database).query(
      DatabaseConstants.tableReviews,
      orderBy: DatabaseConstants.colReviewId,
    );
    await upgraded.close();

    expect(
      [
        for (final r in rows)
          (
            r[DatabaseConstants.colReviewId],
            r[DatabaseConstants.colState],
            r[DatabaseConstants.colScheduledDays],
          ),
      ],
      [
        ('a', 0, 0),
        ('b', learning, 1),
        ('c', review, 18),
        ('d', review, 0),
        ('e', 0, 16),
      ],
    );
    for (final r in rows) {
      expect(r[DatabaseConstants.colSyncStatus], 'pending');
    }
  });

  test('v9 migration gives cards tags and pulls everything again', () async {
    const dbName = 'test_v9_migration.db';
    final path = join(await getDatabasesPath(), dbName);
    await deleteDatabase(path);
    addTearDown(() => deleteDatabase(path));
    SharedPreferences.setMockInitialValues({
      'last_pull_timestamp': '2026-05-01T00:00:00.000Z',
      'user_id': 'user-1',
    });

    final v8 = await openDatabase(
      path,
      version: 8,
      onCreate: (db, _) async {
        for (final sql in _createStatementsV8) {
          await db.execute(sql);
        }
      },
    );
    final now = DateTime.utc(2026, 5, 1).toIso8601String();
    await v8.insert(DatabaseConstants.tableDecks, {
      DatabaseConstants.colDeckId: 'deck-1',
      DatabaseConstants.colDeckName: 'Deck',
      DatabaseConstants.colUserId: 'user-1',
      DatabaseConstants.colCreatedAt: now,
      DatabaseConstants.colUpdatedAt: now,
    });
    await v8.insert(DatabaseConstants.tableCards, {
      DatabaseConstants.colCardId: 'card-1',
      DatabaseConstants.colDeckId: 'deck-1',
      DatabaseConstants.colUserId: 'user-1',
      DatabaseConstants.colFront: 'Q',
      DatabaseConstants.colBack: 'A',
      DatabaseConstants.colReps: 4,
      DatabaseConstants.colCreatedAt: now,
      DatabaseConstants.colUpdatedAt: now,
      DatabaseConstants.colDueDate: now,
    });
    await v8.close();

    final upgraded = DatabaseHelper.forTesting(dbName: dbName);
    final card = await CardRepository(dbHelper: upgraded).getById('card-1');
    await upgraded.close();

    expect(card!.tags, isEmpty);
    expect(card.front, 'Q');
    expect(card.reps, 4);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('last_pull_timestamp'), isNull);
    expect(prefs.getString('user_id'), 'user-1');
  });
}
