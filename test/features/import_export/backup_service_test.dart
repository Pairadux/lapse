import 'package:flutter_test/flutter_test.dart';
import 'package:lapse/core/database/database_constants.dart';
import 'package:lapse/core/database/database_helper.dart';
import 'package:lapse/core/domain/sync_status.dart';
import 'package:lapse/features/cards/data/card_repository.dart';
import 'package:lapse/features/cards/domain/flashcard.dart';
import 'package:lapse/features/decks/data/deck_repository.dart';
import 'package:lapse/features/decks/domain/deck.dart';
import 'package:lapse/features/import_export/data/backup_service.dart';
import 'package:lapse/features/import_export/domain/backup.dart';
import 'package:lapse/features/study/application/fsrs_service.dart';
import 'package:lapse/features/study/data/review_repository.dart';
import 'package:lapse/features/study/domain/rating.dart';
import 'package:path/path.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  const dbName = 'test_backup_service.db';
  late DatabaseHelper helper;
  late DeckRepository decks;
  late CardRepository cards;
  late ReviewRepository reviews;
  late BackupService service;

  final monday = DateTime.utc(2026, 12, 21, 9);
  final friday = DateTime.utc(2026, 12, 25, 9);

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    helper = DatabaseHelper.forTesting(dbName: dbName);
    decks = DeckRepository(dbHelper: helper);
    cards = CardRepository(dbHelper: helper);
    reviews = ReviewRepository(dbHelper: helper);
    service = BackupService(dbHelper: helper);
  });

  tearDown(() async {
    await helper.close();
    await deleteDatabase(join(await getDatabasesPath(), dbName));
  });

  /// As if this device had been signed in to an account.
  void useAccount() =>
      SharedPreferences.setMockInitialValues({'stored_user_id': 'me'});

  Deck deck(String id, {String? parent, DateTime? editedAt}) => Deck(
    deckId: id,
    parentId: parent,
    deckName: 'Deck $id',
    createdAt: monday,
    updatedAt: editedAt ?? monday,
  );

  Flashcard card(String id, {String deckId = 'd1', DateTime? editedAt}) =>
      Flashcard.newCard(
        deckId: deckId,
        front: id,
        back: 'back',
      ).withId(id, editedAt ?? monday);

  Backup backup({
    List<Deck> decks = const [],
    List<Flashcard> cards = const [],
  }) =>
      Backup(createdAt: monday, decks: decks, cards: cards, reviews: const []);

  Future<Map<String, Object?>?> rowOf(
    String table,
    String idColumn,
    String id,
  ) async {
    final db = await helper.database;
    final rows = await db.query(table, where: '$idColumn = ?', whereArgs: [id]);
    return rows.firstOrNull;
  }

  Future<String?> parentOf(String deckId) async =>
      (await decks.getById(deckId))!.parentId;

  /// Studies [card] once and saves that, as the study screen does.
  Future<Flashcard> study(Flashcard card) async {
    final result = FsrsService().processReview(card, Rating.good);
    await cards.updateSchedule(result.updatedCard);
    await reviews.addReview(result.review);
    return (await cards.getById(card.cardId))!;
  }

  test('a backup leaves out what is deleted', () async {
    for (final id in ['d1', 'd2']) {
      await decks.create(deck(id));
    }
    for (final (id, deckId) in [('a', 'd1'), ('b', 'd1'), ('c', 'd2')]) {
      await study(await cards.create(card(id, deckId: deckId)));
    }
    await cards.delete('b');
    await decks.delete('d2');

    final made = await service.create();

    expect(made.decks.map((d) => d.deckId), ['d1']);
    expect(made.cards.map((c) => c.cardId), ['a']);
    expect(made.reviews.map((r) => r.cardId), ['a']);
  });

  test('moves everything to an empty device, through a file', () async {
    await decks.create(deck('d1'));
    await decks.create(deck('d2', parent: 'd1'));
    await cards.create(card('new'));
    final studied = await study(await cards.create(card('a', deckId: 'd2')));
    final file = (await service.create()).encode();
    final before = await service.create();
    await helper.clearAllData();

    final read = Backup.decode(file);
    final plan = await service.plan(read);
    expect((await service.create()).decks, isEmpty, reason: 'only planned');
    expect(plan.decks.added, hasLength(2));
    expect(plan.cards.added, hasLength(2));
    expect(plan.reviews, hasLength(1));
    await service.restore(read);

    final after = await service.create();
    expect(after.decks, before.decks);
    expect(after.cards, before.cards);
    expect(after.reviews, before.reviews);
    expect((await cards.getById('a'))!.dueDate, studied.dueDate);
    expect((await service.plan(read)).isEmpty, isTrue);
  });

  test('brings back a deleted deck and keeps the studying since', () async {
    await decks.create(deck('d1'));
    await decks.create(deck('d2'));
    final kept = await cards.create(card('kept'));
    await cards.create(card('lost', deckId: 'd2'));
    final made = await service.create();

    final studied = await study(kept);
    await cards.create(card('later'));
    await decks.delete('d2');
    final deletedAt = DateTime.now().toUtc();
    final plan = await service.plan(made);
    expect(plan.decks.added, hasLength(1));
    expect(plan.cards.added, hasLength(1));
    expect(plan.cards.updated, isEmpty);
    expect((plan.decksAfter, plan.cardsAfter), (2, 3));
    await service.restore(made);

    expect(await cards.getById('kept'), studied);
    expect(await cards.getById('later'), isNotNull);
    expect(await reviews.getReviewsForCard('kept'), hasLength(1));
    final back = (await cards.getById('lost'))!;
    expect(back.deckId, 'd2');
    expect(await decks.getById('d2'), isNotNull);
    expect(
      back.updatedAt.isBefore(deletedAt),
      isFalse,
      reason: 'must count as newer than the delete',
    );
    expect(back.syncStatus, SyncStatus.pending);
  });

  test('replaces a card only with a newer version', () async {
    await decks.create(deck('d1'));
    await cards.create(card('newer here', editedAt: friday));
    await cards.create(card('older here'));
    await study(await cards.create(card('has a review')));

    final changed = card('older here', editedAt: friday).copyWith(back: 'new');
    final file = backup(
      decks: [deck('d1')],
      cards: [
        card('newer here').copyWith(back: 'old'),
        changed,
        card('has a review', editedAt: DateTime.utc(2100)),
      ],
    );
    expect((await service.plan(file)).cards.updated, hasLength(2));
    await service.restore(file);

    expect((await cards.getById('newer here'))!.back, 'back');
    final updated = (await cards.getById('older here'))!;
    expect(updated.back, 'new');
    expect(updated.updatedAt, friday);
    expect(updated.syncStatus, SyncStatus.pending);
    expect(
      await reviews.getReviewsForCard('has a review'),
      hasLength(1),
      reason: 'replacing a card must not delete its reviews',
    );
  });

  group('the time of a card that is not on this device', () {
    final file = backup(decks: [deck('d1')], cards: [card('a')]);

    test('is now with an account, which may know it as deleted', () async {
      useAccount();
      final start = DateTime.now().toUtc();
      await service.restore(file);

      final restored = (await cards.getById('a'))!;
      expect(restored.updatedAt.isBefore(start), isFalse);
      expect(restored.userId, 'me');
      expect((await decks.getById('d1'))!.userId, 'me');
    });

    test('stays without one, so an account signed in to later can have a '
        'newer version', () async {
      await service.restore(file);

      final restored = (await cards.getById('a'))!;
      expect(restored.updatedAt, monday);
      expect(restored.userId, isEmpty);
    });
  });

  test('restored reviews go to the account, each once', () async {
    await decks.create(deck('d1'));
    await study(await cards.create(card('a')));
    final made = await service.create();
    await helper.clearAllData();
    useAccount();

    await service.restore(made);
    await service.restore(made);

    final id = made.reviews.single.reviewId;
    final row = await rowOf(
      DatabaseConstants.tableReviews,
      DatabaseConstants.colReviewId,
      id,
    );
    expect(row![DatabaseConstants.colUserId], 'me');
    expect(row[DatabaseConstants.colSyncStatus], SyncStatus.pending.name);
    expect(await reviews.getReviewsForCard('a'), hasLength(1));
  });

  group('a deck that would not show up anywhere goes to the top level', () {
    test('because its parent is gone', () async {
      await service.restore(
        backup(
          decks: [
            deck('child', parent: 'gone'),
            deck('grandchild', parent: 'child'),
          ],
        ),
      );

      expect(await parentOf('child'), isNull);
      expect(await parentOf('grandchild'), 'child');
    });

    test('because both sides moved one into the other', () async {
      await decks.create(deck('a'));
      await decks.create(deck('b', parent: 'a', editedAt: friday));

      await service.restore(
        backup(
          decks: [
            deck('a', parent: 'b', editedAt: friday),
            deck('b'),
          ],
        ),
      );

      expect(await parentOf('a'), isNull);
      expect(await parentOf('b'), 'a');
      expect(await decks.getDescendantIds(null), ['a', 'b']);
    });
  });
}

extension on Flashcard {
  /// A copy with the given id, created and edited at [time].
  Flashcard withId(String id, DateTime time) => Flashcard.fromMap({
    ...toMap(),
    DatabaseConstants.colCardId: id,
    DatabaseConstants.colCreatedAt: time.toIso8601String(),
    DatabaseConstants.colUpdatedAt: time.toIso8601String(),
    DatabaseConstants.colDueDate: time.toIso8601String(),
  });
}
