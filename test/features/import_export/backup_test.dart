import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:lapse/features/cards/domain/flashcard.dart';
import 'package:lapse/features/decks/domain/deck.dart';
import 'package:lapse/features/import_export/domain/backup.dart';
import 'package:lapse/features/study/domain/rating.dart';
import 'package:lapse/features/study/domain/review.dart';

void main() {
  final time = DateTime.utc(2026, 12, 21, 18, 30, 5, 123, 456);
  final parent = Deck(
    deckId: 'd1',
    deckName: 'Japanese',
    createdAt: time,
    updatedAt: time,
  );
  final child = Deck(
    deckId: 'd2',
    parentId: 'd1',
    deckName: '動詞',
    createdAt: time,
    updatedAt: time,
  );
  final studied = Flashcard(
    cardId: 'c1',
    deckId: 'd2',
    front: '食[た]べる',
    back: 'to "eat"\n**now**',
    tags: const ['japanese/verb', 'n5'],
    createdAt: time,
    updatedAt: time.add(const Duration(days: 3)),
    dueDate: time.add(const Duration(days: 21)),
    stability: 18.25,
    difficulty: 5,
    elapsedDays: 3,
    scheduledDays: 18,
    reps: 4,
    lapses: 1,
    lastReview: time.add(const Duration(days: 3)),
    cardState: CardState.relearning,
    step: 0,
  );
  final unstarted = Flashcard(
    cardId: 'c2',
    deckId: 'd1',
    front: 'front',
    back: 'back',
    createdAt: time,
    updatedAt: time,
    dueDate: time,
    stability: 0,
    difficulty: 0,
    elapsedDays: 0,
    scheduledDays: 0,
    reps: 0,
    lapses: 0,
    cardState: CardState.newCard,
  );
  final review = Review(
    reviewId: 'r1',
    cardId: 'c1',
    reviewedAt: time,
    rating: Rating.again,
    scheduledDays: 0,
    elapsedDays: 3,
    state: CardState.review,
  );
  final backup = Backup(
    createdAt: time,
    decks: [parent, child],
    cards: [studied, unstarted],
    reviews: [review],
  );

  /// The file [backup] makes, changed by [edit].
  String edited(void Function(Map<String, dynamic> json) edit) {
    final json = jsonDecode(backup.encode()) as Map<String, dynamic>;
    edit(json);
    return jsonEncode(json);
  }

  Matcher refused(String reason) => throwsA(
    isA<BackupException>().having((e) => '$e', 'message', contains(reason)),
  );

  test('reads back everything it writes', () {
    final read = Backup.decode(backup.encode());

    expect(read.createdAt, backup.createdAt);
    expect(read.decks, backup.decks);
    expect(read.cards, backup.cards);
    expect([for (final r in read.reviews) r.toMap()], [review.toMap()]);
  });

  test('keeps the schedule apart from the text and leaves out the account', () {
    final owned = Backup(
      createdAt: time,
      decks: [parent.copyWith(userId: 'account-id')],
      cards: [unstarted.copyWith(userId: 'account-id')],
      reviews: const [],
    );
    final json = jsonDecode(owned.encode()) as Map<String, dynamic>;
    final card = (json['cards'] as List).single as Map<String, dynamic>;

    expect(json['version'], 1);
    expect(card.keys, [
      'id',
      'deck',
      'front',
      'back',
      'tags',
      'created_at',
      'updated_at',
      'schedule',
    ]);
    expect(owned.encode(), isNot(contains('account-id')));
  });

  test('ignores fields it does not know', () {
    final content = edited((json) => json['settings'] = {'theme': 'light'});
    expect(Backup.decode(content).cards, backup.cards);
  });

  test('refuses other files', () {
    for (final content in ['deck,front,back', '', '[]', '{"decks": []}']) {
      expect(() => Backup.decode(content), refused("isn't a Lapse backup"));
    }
    final cut = backup.encode();
    expect(
      () => Backup.decode(cut.substring(0, cut.length ~/ 2)),
      refused('part of it is missing'),
    );
  });

  test('refuses a file from a newer version', () {
    expect(
      () => Backup.decode(edited((json) => json['version'] = 2)),
      refused('newer version of Lapse'),
    );
  });

  test('refuses a damaged file and says what is wrong', () {
    Map<String, dynamic> first(Map<String, dynamic> json, String list) =>
        (json[list] as List).first as Map<String, dynamic>;

    for (final (field, damage) in <(String, void Function(dynamic))>[
      ('cards', (json) => json.remove('cards')),
      ('front', (json) => first(json, 'cards').remove('front')),
      ('tags', (json) => first(json, 'cards')['tags'] = [1]),
      ('deck', (json) => first(json, 'cards')['deck'] = 'gone'),
      ('state', (json) => first(json, 'cards')['schedule']['state'] = 4),
      ('state', (json) => first(json, 'reviews')['state'] = -1),
      ('due', (json) => first(json, 'cards')['schedule']['due'] = 'soon'),
      ('card', (json) => first(json, 'reviews')['card'] = 'gone'),
      ('rating', (json) => first(json, 'reviews')['rating'] = 0),
      ('version', (json) => json['version'] = '1'),
    ]) {
      expect(
        () => Backup.decode(edited(damage)),
        refused('damaged ("$field"'),
        reason: field,
      );
    }
  });
}
