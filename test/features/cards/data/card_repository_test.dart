import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:lapse/core/database/database_helper.dart';
import 'package:lapse/core/domain/sync_status.dart';
import 'package:lapse/core/utils/study_day.dart';
import 'package:lapse/features/cards/data/card_repository.dart';
import 'package:lapse/features/cards/domain/due_rule.dart';
import 'package:lapse/features/cards/domain/flashcard.dart';
import 'package:lapse/features/decks/data/deck_repository.dart';
import 'package:lapse/features/decks/domain/deck.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late DatabaseHelper helper;
  late DeckRepository deckRepo;
  late CardRepository cardRepo;
  late String dbName;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    dbName = 'test_card_repo_${DateTime.now().microsecondsSinceEpoch}.db';
    helper = DatabaseHelper.forTesting(dbName: dbName);
    deckRepo = DeckRepository(dbHelper: helper);
    cardRepo = CardRepository(dbHelper: helper);
  });

  tearDown(() async {
    await helper.close();
    final dbPath = await getDatabasesPath();
    await deleteDatabase(join(dbPath, dbName));
  });

  /// Insert a parent deck to satisfy FK constraints.
  Future<void> insertParentDeck({String id = 'deck-1'}) async {
    final now = DateTime.now();
    await deckRepo.create(
      Deck(deckId: id, deckName: 'Parent', createdAt: now, updatedAt: now),
    );
  }

  Flashcard makeCard({
    String id = 'card-1',
    String deckId = 'deck-1',
    String front = 'Q',
    String back = 'A',
    DateTime? dueDate,
    DateTime? createdAt,
    DateTime? updatedAt,
    CardState state = CardState.review,
  }) {
    final now = DateTime.now();
    final created = createdAt ?? now;
    return Flashcard(
      cardId: id,
      deckId: deckId,
      front: front,
      back: back,
      createdAt: created,
      updatedAt: updatedAt ?? created,
      dueDate: dueDate ?? created,
      stability: 0.0,
      difficulty: 0.0,
      elapsedDays: 0,
      scheduledDays: 0,
      reps: 0,
      lapses: 0,
      cardState: state,
    );
  }

  test('create + getById round-trip', () async {
    await insertParentDeck();
    final card = makeCard(
      front: 'Hello',
      back: 'World',
      state: CardState.newCard,
    );
    await cardRepo.create(card);

    final fetched = await cardRepo.getById('card-1');
    expect(fetched, isNotNull);
    expect(fetched!.cardId, 'card-1');
    expect(fetched.front, 'Hello');
    expect(fetched.back, 'World');
    expect(fetched.cardState, CardState.newCard);
  });

  test('getByDeckId returns only matching deck cards', () async {
    await insertParentDeck(id: 'deck-a');
    await insertParentDeck(id: 'deck-b');
    await cardRepo.create(makeCard(id: 'c1', deckId: 'deck-a'));
    await cardRepo.create(makeCard(id: 'c2', deckId: 'deck-a'));
    await cardRepo.create(makeCard(id: 'c3', deckId: 'deck-b'));

    final cards = await cardRepo.getByDeckId('deck-a');
    expect(cards, hasLength(2));
    expect(cards.every((c) => c.deckId == 'deck-a'), isTrue);
  });

  test('getDueCards includes past-due and excludes future-due', () async {
    await insertParentDeck();
    final now = DateTime.now();
    final pastDue = now.subtract(const Duration(hours: 1));
    final futureDue = now.add(const Duration(days: 1));

    await cardRepo.create(makeCard(id: 'past', dueDate: pastDue));
    await cardRepo.create(makeCard(id: 'future', dueDate: futureDue));

    final due = await cardRepo.getDueCards(['deck-1'], newCards: 0, asOf: now);
    expect(due, hasLength(1));
    expect(due.first.cardId, 'past');
  });

  test('update persists changes and bumps updatedAt', () async {
    await insertParentDeck();
    final original = makeCard();
    await cardRepo.create(original);

    await Future<void>.delayed(const Duration(milliseconds: 10));

    final modified = original.copyWith(front: 'Updated Q', back: 'Updated A');
    final updated = await cardRepo.update(modified);
    expect(updated.front, 'Updated Q');
    expect(updated.updatedAt.isAfter(original.updatedAt), isTrue);

    final fetched = await cardRepo.getById('card-1');
    expect(fetched!.front, 'Updated Q');
    expect(fetched.back, 'Updated A');
  });

  test('updateText keeps the stored schedule and deck', () async {
    await insertParentDeck();
    await insertParentDeck(id: 'deck-2');
    await cardRepo.create(makeCard());
    final due = DateTime.utc(2030);
    await cardRepo.update(
      makeCard().copyWith(
        deckId: 'deck-2',
        reps: 3,
        cardState: CardState.review,
        dueDate: due,
      ),
    );
    final pending = (await cardRepo.getById('card-1'))!;
    await cardRepo.markSynced({'card-1': pending.updatedAt.toIso8601String()});
    final before = (await cardRepo.getById('card-1'))!;
    expect(before.syncStatus, SyncStatus.synced);
    await Future<void>.delayed(const Duration(milliseconds: 10));

    final saved = await cardRepo.updateText(
      'card-1',
      front: 'F',
      back: 'B',
      tags: const ['verb'],
    );

    expect(saved, isTrue);
    final after = (await cardRepo.getById('card-1'))!;
    expect(after.updatedAt.isAfter(before.updatedAt), isTrue);
    expect(
      after,
      before.copyWith(
        front: 'F',
        back: 'B',
        tags: ['verb'],
        updatedAt: after.updatedAt,
        syncStatus: SyncStatus.pending,
      ),
    );
  });

  test('updateText leaves a deleted card deleted', () async {
    await insertParentDeck();
    await cardRepo.create(makeCard());
    await cardRepo.delete('card-1');

    expect(
      await cardRepo.updateText(
        'card-1',
        front: 'F',
        back: 'B',
        tags: const ['verb'],
      ),
      isFalse,
    );
    expect(await cardRepo.getById('card-1'), isNull);
  });

  test('updateSchedule keeps the stored text, tags and deck', () async {
    await insertParentDeck();
    await insertParentDeck(id: 'deck-2');
    await cardRepo.create(makeCard(state: CardState.newCard));
    final studied = (await cardRepo.getById('card-1'))!;
    await cardRepo.update(
      studied.copyWith(deckId: 'deck-2', front: 'F', back: 'B', tags: ['verb']),
    );
    final before = (await cardRepo.getById('card-1'))!;

    final rated = studied.copyWith(
      dueDate: DateTime.utc(2030),
      stability: 3.5,
      difficulty: 5.5,
      elapsedDays: 1,
      scheduledDays: 4,
      reps: 1,
      lapses: 1,
      lastReview: DateTime.utc(2029),
      cardState: CardState.learning,
      step: 1,
    );
    await cardRepo.updateSchedule(rated);

    final after = (await cardRepo.getById('card-1'))!;
    expect(
      after,
      rated.copyWith(
        deckId: 'deck-2',
        front: 'F',
        back: 'B',
        tags: ['verb'],
        updatedAt: after.updatedAt,
        syncStatus: SyncStatus.pending,
      ),
    );

    // Undoing a card's first review clears its last review and step again.
    await cardRepo.updateSchedule(studied);

    final undone = (await cardRepo.getById('card-1'))!;
    expect(undone, before.copyWith(updatedAt: undone.updatedAt));
  });

  test('updateSchedule leaves a deleted card deleted', () async {
    await insertParentDeck();
    await cardRepo.create(makeCard());
    await cardRepo.delete('card-1');

    await cardRepo.updateSchedule(makeCard());

    expect(await cardRepo.getById('card-1'), isNull);
  });

  test('delete soft-removes card', () async {
    await insertParentDeck();
    await cardRepo.create(makeCard());
    await cardRepo.delete('card-1');

    final fetched = await cardRepo.getById('card-1');
    expect(fetched, isNull);
  });

  group('changing several cards', () {
    /// A studied card that is in sync, last changed long ago.
    Future<Flashcard> insertSynced(
      String id, {
      String deckId = 'deck-1',
    }) async {
      final card = makeCard(
        id: id,
        deckId: deckId,
        createdAt: DateTime.utc(2026),
      ).copyWith(stability: 12.5, reps: 4, tags: ['verb']);
      await cardRepo.create(card);
      final stored = (await cardRepo.getById(id))!;
      await cardRepo.markSynced({
        id: stored.updatedAt.toUtc().toIso8601String(),
      });
      return (await cardRepo.getById(id))!;
    }

    setUp(() async {
      await insertParentDeck();
      await insertParentDeck(id: 'deck-2');
    });

    test('moveAll writes only the deck, and marks the cards to sync', () async {
      final before = await insertSynced('a');
      await insertSynced('b');
      final other = await insertSynced('c');
      expect(before.syncStatus, SyncStatus.synced);

      expect(await cardRepo.moveAll(['a', 'b'], 'deck-2'), 2);

      final after = (await cardRepo.getById('a'))!;
      expect(after.updatedAt.isAfter(before.updatedAt), isTrue);
      expect(
        after,
        before.copyWith(
          deckId: 'deck-2',
          syncStatus: SyncStatus.pending,
          updatedAt: after.updatedAt,
        ),
      );
      expect((await cardRepo.getById('b'))!.deckId, 'deck-2');
      expect(await cardRepo.getById('c'), other);
    });

    test('moveAll skips deleted cards and those already there', () async {
      final there = await insertSynced('there', deckId: 'deck-2');
      await insertSynced('deleted');
      await cardRepo.delete('deleted');
      await insertSynced('here');

      expect(await cardRepo.moveAll(['there', 'deleted', 'here'], 'deck-2'), 1);

      expect(await cardRepo.getById('there'), there);
      expect(await cardRepo.getById('deleted'), isNull);
      final unsynced = await cardRepo.getUnsynced();
      expect(
        {for (final card in unsynced) card.cardId: card.deckId},
        {'deleted': 'deck-1', 'here': 'deck-2'},
      );
    });

    test('deleteAll deletes just those cards and marks them to sync', () async {
      await insertSynced('a');
      await insertSynced('b');
      final kept = await insertSynced('c');

      await cardRepo.deleteAll(['a', 'b']);

      expect(await cardRepo.getByDeckId('deck-1'), [kept]);
      final unsynced = await cardRepo.getUnsynced();
      expect(unsynced.map((card) => card.cardId), ['a', 'b']);
      expect(unsynced.every((card) => card.isDeleted), isTrue);
    });

    test('takes more cards than SQLite takes variables', () async {
      final ids = [for (var i = 0; i < 1200; i++) 'card-$i'];
      final db = await helper.database;
      await db.transaction((txn) async {
        for (final id in ids) {
          await cardRepo.create(makeCard(id: id), txn: txn);
        }
      });

      expect(await cardRepo.moveAll(ids, 'deck-2'), 1200);
      await cardRepo.deleteAll(ids);
      expect(await cardRepo.countAll(), 0);
    });
  });

  test('getById with unknown ID returns null', () async {
    final fetched = await cardRepo.getById('nonexistent');
    expect(fetched, isNull);
  });

  group('sync status', () {
    test('create sets syncStatus to pending', () async {
      await insertParentDeck();
      final card = makeCard();
      final created = await cardRepo.create(card);
      expect(created.syncStatus, SyncStatus.pending);

      final fetched = await cardRepo.getById('card-1');
      expect(fetched!.syncStatus, SyncStatus.pending);
    });

    test('update sets syncStatus to pending', () async {
      await insertParentDeck();
      await cardRepo.create(makeCard());
      final card = (await cardRepo.getById('card-1'))!;
      final updated = await cardRepo.update(card.copyWith(front: 'New Q'));
      expect(updated.syncStatus, SyncStatus.pending);
    });

    test('delete sets syncStatus to pending', () async {
      await insertParentDeck();
      await cardRepo.create(makeCard());
      await cardRepo.delete('card-1');

      final db = await helper.database;
      final rows = await db.query(
        'cards',
        where: 'card_id = ?',
        whereArgs: ['card-1'],
      );
      expect(rows.first['sync_status'], 'pending');
    });

    test('getUnsynced returns pending items only', () async {
      await insertParentDeck();
      await cardRepo.create(makeCard(id: 'c1'));
      await cardRepo.create(makeCard(id: 'c2'));

      final c1 = await cardRepo.getById('c1');
      await cardRepo.markSynced({
        'c1': c1!.updatedAt.toUtc().toIso8601String(),
      });

      final unsynced = await cardRepo.getUnsynced();
      expect(unsynced, hasLength(1));
      expect(unsynced.first.cardId, 'c2');
    });

    test('markSynced updates sync status', () async {
      await insertParentDeck();
      await cardRepo.create(makeCard(id: 'c1'));
      await cardRepo.create(makeCard(id: 'c2'));

      final c1 = await cardRepo.getById('c1');
      final c2 = await cardRepo.getById('c2');
      await cardRepo.markSynced({
        'c1': c1!.updatedAt.toUtc().toIso8601String(),
        'c2': c2!.updatedAt.toUtc().toIso8601String(),
      });

      final unsynced = await cardRepo.getUnsynced();
      expect(unsynced, isEmpty);
    });

    test('markSynced with empty map is a no-op', () async {
      await cardRepo.markSynced({});
      // Should not throw
    });

    test('markSynced skips rows modified after push (TOCTOU guard)', () async {
      await insertParentDeck();
      await cardRepo.create(makeCard(id: 'c1'));
      final original = await cardRepo.getById('c1');
      final pushedTimestamp = original!.updatedAt.toUtc().toIso8601String();

      // Simulate user editing the card after push read it but before markSynced
      await Future<void>.delayed(const Duration(milliseconds: 10));
      await cardRepo.update(original.copyWith(front: 'Edited'));

      // markSynced with the OLD timestamp should not mark as synced
      await cardRepo.markSynced({'c1': pushedTimestamp});

      final card = await cardRepo.getById('c1');
      expect(card!.syncStatus, SyncStatus.pending);
      expect(card.front, 'Edited');
    });

    test('markSynced applies only to matching timestamps', () async {
      await insertParentDeck();
      await cardRepo.create(makeCard(id: 'c1'));
      await cardRepo.create(makeCard(id: 'c2'));

      final c1 = await cardRepo.getById('c1');
      final c2 = await cardRepo.getById('c2');
      final c1Timestamp = c1!.updatedAt.toUtc().toIso8601String();

      // Edit 'c2' so its timestamp no longer matches
      await Future<void>.delayed(const Duration(milliseconds: 10));
      await cardRepo.update(c2!.copyWith(front: 'Edited'));

      await cardRepo.markSynced({
        'c1': c1Timestamp,
        'c2': c2.updatedAt.toUtc().toIso8601String(), // stale
      });

      final c1After = await cardRepo.getById('c1');
      final c2After = await cardRepo.getById('c2');
      expect(c1After!.syncStatus, SyncStatus.synced); // matched
      expect(c2After!.syncStatus, SyncStatus.pending); // stale, skipped
    });

    test('getUnsynced includes deleted items', () async {
      await insertParentDeck();
      await cardRepo.create(makeCard());
      await cardRepo.delete('card-1');

      final unsynced = await cardRepo.getUnsynced();
      expect(unsynced, hasLength(1));
      expect(unsynced.first.isDeleted, isTrue);
    });
  });

  group('countByDeckId', () {
    test('returns correct count for deck with multiple cards', () async {
      await insertParentDeck();
      await cardRepo.create(makeCard(id: 'c1'));
      await cardRepo.create(makeCard(id: 'c2'));
      await cardRepo.create(makeCard(id: 'c3'));

      final count = await cardRepo.countByDeckId('deck-1');
      expect(count, 3);
    });

    test('returns 0 for empty deck', () async {
      await insertParentDeck();

      final count = await cardRepo.countByDeckId('deck-1');
      expect(count, 0);
    });

    test('excludes deleted cards from count', () async {
      await insertParentDeck();
      await cardRepo.create(makeCard(id: 'c1'));
      await cardRepo.create(makeCard(id: 'c2'));
      await cardRepo.delete('c1');

      final count = await cardRepo.countByDeckId('deck-1');
      expect(count, 1);
    });

    test('returns 0 for non-existent deck', () async {
      final count = await cardRepo.countByDeckId('nonexistent');
      expect(count, 0);
    });

    test('counts cards only in specified deck, ignoring others', () async {
      await insertParentDeck(id: 'deck-a');
      await insertParentDeck(id: 'deck-b');
      await cardRepo.create(makeCard(id: 'c-a1', deckId: 'deck-a'));
      await cardRepo.create(makeCard(id: 'c-a2', deckId: 'deck-a'));
      await cardRepo.create(makeCard(id: 'c-b1', deckId: 'deck-b'));

      expect(await cardRepo.countByDeckId('deck-a'), 2);
      expect(await cardRepo.countByDeckId('deck-b'), 1);
    });
  });

  group('study days with cards due', () {
    /// A card due at [hour] on the calendar date [days] from today's.
    Future<void> addCard(String id, {required int days, required int hour}) {
      final today = StudyDay.of(DateTime.now());
      return cardRepo.create(
        makeCard(
          id: id,
          dueDate: DateTime(today.year, today.month, today.day + days, hour),
          state: CardState.review,
        ),
      );
    }

    DateTime day(int days) {
      final today = StudyDay.of(DateTime.now());
      return DateTime(today.year, today.month, today.day + days);
    }

    setUp(insertParentDeck);

    test('a card due before 4am counts for the day before', () async {
      await addCard('evening', days: 1, hour: 20);
      await addCard('night', days: 2, hour: 3);
      await addCard('morning', days: 2, hour: 4);

      expect(await cardRepo.getDueDateCounts(), {day(1): 2, day(2): 1});
      expect(await cardRepo.getDistinctDueDates(), [day(1), day(2)]);
    });

    test('new cards are not on the forecast', () async {
      await cardRepo.create(makeCard(state: CardState.newCard));

      expect(await cardRepo.getDueDateCounts(), isEmpty);
    });

    test('reminder days start today', () async {
      await addCard('yesterday', days: 0, hour: 3);
      await addCard('today', days: 0, hour: 4);

      expect(await cardRepo.getDueDateCounts(), {day(-1): 1, day(0): 1});
      expect(await cardRepo.getDistinctDueDates(), [day(0)]);
    });
  });

  group('getByDeckId edge cases', () {
    test('returns empty list for non-existent deck', () async {
      final cards = await cardRepo.getByDeckId('nonexistent');
      expect(cards, isEmpty);
    });

    test('excludes deleted cards', () async {
      await insertParentDeck();
      await cardRepo.create(makeCard(id: 'c1'));
      await cardRepo.create(makeCard(id: 'c2'));
      await cardRepo.delete('c1');

      final cards = await cardRepo.getByDeckId('deck-1');
      expect(cards, hasLength(1));
      expect(cards.first.cardId, 'c2');
    });
  });

  group('getByDeckId pagination', () {
    test('limit and offset return the correct page', () async {
      await insertParentDeck(id: 'deck-a');
      final base = DateTime(2026, 1, 1);
      for (var i = 1; i <= 5; i++) {
        await cardRepo.create(
          makeCard(
            id: 'c$i',
            deckId: 'deck-a',
            createdAt: base.add(Duration(seconds: i)),
          ),
        );
      }

      final page = await cardRepo.getByDeckId('deck-a', limit: 2, offset: 1);
      expect(page.map((c) => c.cardId).toList(), ['c2', 'c3']);
    });

    test('limit larger than result set returns all results', () async {
      await insertParentDeck();
      await cardRepo.create(makeCard(id: 'c1'));
      await cardRepo.create(makeCard(id: 'c2'));

      final cards = await cardRepo.getByDeckId('deck-1', limit: 100);
      expect(cards, hasLength(2));
    });

    test('limit without offset defaults to first page', () async {
      await insertParentDeck(id: 'deck-a');
      final base = DateTime(2026, 1, 1);
      for (var i = 1; i <= 5; i++) {
        await cardRepo.create(
          makeCard(
            id: 'c$i',
            deckId: 'deck-a',
            createdAt: base.add(Duration(seconds: i)),
          ),
        );
      }

      final page = await cardRepo.getByDeckId('deck-a', limit: 2);
      expect(page.map((c) => c.cardId).toList(), ['c1', 'c2']);
    });

    test('limit of zero throws ArgumentError', () async {
      expect(
        () => cardRepo.getByDeckId('deck-1', limit: 0),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('negative offset throws ArgumentError', () async {
      expect(
        () => cardRepo.getByDeckId('deck-1', offset: -1),
        throwsA(isA<ArgumentError>()),
      );
    });
  });

  group('getDueCards edge cases', () {
    test('returns empty list when no cards are due', () async {
      await insertParentDeck();
      final future = DateTime.now().add(const Duration(days: 7));

      await cardRepo.create(makeCard(id: 'c1', dueDate: future));

      final due = await cardRepo.getDueCards(['deck-1'], newCards: 0);
      expect(due, isEmpty);
    });

    test('excludes deleted cards from due results', () async {
      await insertParentDeck();
      final now = DateTime.now();

      await cardRepo.create(makeCard(id: 'c1', dueDate: now));
      await cardRepo.create(makeCard(id: 'c2', dueDate: now));
      await cardRepo.delete('c1');

      final due = await cardRepo.getDueCards(['deck-1'], newCards: 0);
      expect(due, hasLength(1));
      expect(due.first.cardId, 'c2');
    });

    test('respects custom asOf cutoff time', () async {
      await insertParentDeck();
      final now = DateTime.now();
      final past = now.subtract(const Duration(hours: 2));
      final recent = now.subtract(const Duration(minutes: 30));
      final future = now.add(const Duration(hours: 1));

      await cardRepo.create(makeCard(id: 'c-very-past', dueDate: past));
      // Learning cards are due to the minute; others are due all day.
      await cardRepo.create(
        makeCard(
          id: 'c-recent',
          dueDate: recent.add(const Duration(minutes: 1)),
          state: CardState.learning,
        ),
      );
      await cardRepo.create(
        makeCard(id: 'c-future', dueDate: future, state: CardState.learning),
      );

      // Query as of now - should get both past cards
      final all = await cardRepo.getDueCards(
        ['deck-1'],
        newCards: 0,
        asOf: now,
      );
      expect(all, hasLength(2));

      // Query as of recent time - should only get the very past card
      final filtered = await cardRepo.getDueCards(
        ['deck-1'],
        newCards: 0,
        asOf: recent,
      );
      expect(filtered, hasLength(1));
      expect(filtered.first.cardId, 'c-very-past');
    });

    test('finds the same cards as the due rule', () async {
      await insertParentDeck();
      final now = DateTime(2026, 6, 15, 8);
      final cards = [
        for (final state in [
          CardState.review,
          CardState.learning,
          CardState.relearning,
        ])
          for (final (i, dueDate) in [
            DateTime(2026, 6, 14, 20),
            now,
            DateTime(2026, 6, 15, 8, 1),
            DateTime(2026, 6, 16, 3, 59),
            DateTime(2026, 6, 16, 4),
          ].indexed)
            makeCard(id: '${state.name}-$i', dueDate: dueDate, state: state),
      ];
      for (final card in cards) {
        await cardRepo.create(card);
      }

      final due = await cardRepo.getDueCards(
        ['deck-1'],
        newCards: 0,
        asOf: now,
      );

      expect(due.map((c) => c.cardId).toSet(), {
        for (final card in cards.where(DueRule(now).isDue)) card.cardId,
      });
      expect(due, hasLength(4 + 2 + 2));
    });

    test('due cards of every deck come before new ones', () async {
      await insertParentDeck();
      await insertParentDeck(id: 'deck-2');
      final now = DateTime(2026, 6, 15, 8);
      for (final (id, deckId, state, dueDate) in [
        ('new-2', 'deck-1', CardState.newCard, DateTime(2026, 6, 2)),
        ('due-2', 'deck-1', CardState.review, DateTime(2026, 6, 14)),
        ('new-1', 'deck-2', CardState.newCard, DateTime(2026, 6, 1)),
        ('new-3', 'deck-2', CardState.newCard, DateTime(2026, 6, 3)),
        ('due-1', 'deck-2', CardState.review, DateTime(2026, 6, 13)),
      ]) {
        await cardRepo.create(
          makeCard(id: id, deckId: deckId, state: state, dueDate: dueDate),
        );
      }

      Future<List<String>> ids(int newCards) async => [
        for (final card in await cardRepo.getDueCards(
          ['deck-1', 'deck-2'],
          newCards: newCards,
          asOf: now,
        ))
          card.cardId,
      ];

      expect(await ids(2), ['due-1', 'due-2', 'new-1', 'new-2']);
      expect(await ids(0), ['due-1', 'due-2']);
      expect(await ids(50), ['due-1', 'due-2', 'new-1', 'new-2', 'new-3']);
    });

    test('returns results ordered by due date', () async {
      await insertParentDeck();
      final now = DateTime.now();

      await cardRepo.create(
        makeCard(id: 'c1', dueDate: now.subtract(const Duration(hours: 3))),
      );
      await cardRepo.create(
        makeCard(id: 'c2', dueDate: now.subtract(const Duration(hours: 1))),
      );
      await cardRepo.create(
        makeCard(id: 'c3', dueDate: now.subtract(const Duration(hours: 2))),
      );

      final due = await cardRepo.getDueCards(['deck-1'], newCards: 0);
      expect(due.map((c) => c.cardId).toList(), ['c1', 'c3', 'c2']);
    });
  });

  group('frontExistsInDeck', () {
    setUp(insertParentDeck);

    Future<bool> exists(String front, {String? excludeCardId}) =>
        cardRepo.frontExistsInDeck(
          front: front,
          deckId: 'deck-1',
          excludeCardId: excludeCardId,
        );

    test('ignores case and surrounding spaces', () async {
      await cardRepo.create(makeCard(front: 'Hablar'));

      expect(await exists(' hablar '), isTrue);
      expect(await exists('comer'), isFalse);
      expect(await exists('hablar', excludeCardId: 'card-1'), isFalse);
    });

    test('ignores deleted cards', () async {
      await cardRepo.create(makeCard(front: 'Hablar'));
      await cardRepo.delete('card-1');

      expect(await exists('Hablar'), isFalse);
    });

    test('ignores furigana unless the readings differ', () async {
      await cardRepo.create(makeCard(front: '辛[から]い'));

      expect(await exists('辛い'), isTrue);
      expect(await exists('辛[つら]い'), isFalse);
    });
  });

  test('getAllTags lists each tag in use once, in order', () async {
    await insertParentDeck();
    await cardRepo.create(makeCard(id: 'c1').copyWith(tags: ['verb', 'N5']));
    await cardRepo.create(makeCard(id: 'c2').copyWith(tags: ['Verb', 'food']));
    await cardRepo.create(makeCard(id: 'c3'));
    await cardRepo.create(makeCard(id: 'c4').copyWith(tags: ['gone']));
    await cardRepo.delete('c4');

    final tags = await cardRepo.getAllTags();

    expect(tags.map((tag) => tag.toLowerCase()), ['food', 'n5', 'verb']);
  });
}
