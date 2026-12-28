import 'dart:convert';

import 'package:lapse/features/cards/domain/flashcard.dart';
import 'package:lapse/features/decks/domain/deck.dart';
import 'package:lapse/features/study/domain/rating.dart';
import 'package:lapse/features/study/domain/review.dart';

/// Every deck and card, with its schedule, and the review history.
///
/// In a file it's JSON, in the layout [encode] writes. That has its own field
/// names and a [version], so the database can change without breaking old
/// files. A card's schedule is an object of its own, apart from its text: the
/// planned Note/Card split will read the text into a note and the schedule into
/// a card with the same id. Card states and ratings are the numbers the server
/// stores. Account ids are left out, so a backup can be restored without the
/// account, or into a new one.
class Backup {
  static const _format = 'lapse-backup';

  /// Raise it when an app that knows only the old layout would misread the new
  /// one, and keep [decode] reading every older version.
  static const version = 1;

  final DateTime createdAt;
  final List<Deck> decks;
  final List<Flashcard> cards;
  final List<Review> reviews;

  const Backup({
    required this.createdAt,
    required this.decks,
    required this.cards,
    required this.reviews,
  });

  String encode() => jsonEncode({
    'format': _format,
    'version': version,
    'created_at': _time(createdAt),
    'decks': [
      for (final deck in decks)
        {
          'id': deck.deckId,
          'parent': deck.parentId,
          'name': deck.deckName,
          'created_at': _time(deck.createdAt),
          'updated_at': _time(deck.updatedAt),
        },
    ],
    'cards': [
      for (final card in cards)
        {
          'id': card.cardId,
          'deck': card.deckId,
          'front': card.front,
          'back': card.back,
          'tags': card.tags,
          'created_at': _time(card.createdAt),
          'updated_at': _time(card.updatedAt),
          'schedule': {
            'state': card.cardState.index,
            'due': _time(card.dueDate),
            'last_review': switch (card.lastReview) {
              null => null,
              final time => _time(time),
            },
            'stability': card.stability,
            'difficulty': card.difficulty,
            'elapsed_days': card.elapsedDays,
            'scheduled_days': card.scheduledDays,
            'reps': card.reps,
            'lapses': card.lapses,
            'step': card.step,
          },
        },
    ],
    'reviews': [
      for (final review in reviews)
        {
          'id': review.reviewId,
          'card': review.cardId,
          'reviewed_at': _time(review.reviewedAt),
          'rating': review.rating.value,
          'state': review.state.index,
          'elapsed_days': review.elapsedDays,
          'scheduled_days': review.scheduledDays,
        },
    ],
  });

  static String _time(DateTime time) => time.toUtc().toIso8601String();

  /// Reads what [encode] wrote. All or nothing: a file with anything missing
  /// or out of place throws a [BackupException].
  factory Backup.decode(String content) {
    final Object? json;
    try {
      json = jsonDecode(content);
    } on FormatException {
      throw const BackupException(
        "it isn't a Lapse backup, or part of it is missing",
      );
    }
    if (json is! Map<String, dynamic> || json['format'] != _format) {
      throw const BackupException("it isn't a Lapse backup");
    }
    try {
      if (json.read<int>('version') > version) {
        throw const BackupException(
          'it was made by a newer version of Lapse. Update the app first',
        );
      }
      return Backup._fromJson(json);
    } on FormatException catch (e) {
      throw BackupException('the file is damaged (${e.message})');
    }
  }

  factory Backup._fromJson(Map<String, dynamic> json) {
    final decks = [
      for (final deck in json.objects('decks'))
        Deck(
          deckId: deck.read('id'),
          parentId: deck.read('parent'),
          deckName: deck.read('name'),
          createdAt: deck.time('created_at'),
          updatedAt: deck.time('updated_at'),
        ),
    ];
    final deckIds = {for (final deck in decks) deck.deckId};
    final cards = [
      for (final card in json.objects('cards'))
        _cardFromJson(card, card.read('schedule'), deckIds),
    ];
    final cardIds = {for (final card in cards) card.cardId};
    return Backup(
      createdAt: json.time('created_at'),
      decks: decks,
      cards: cards,
      reviews: [
        for (final review in json.objects('reviews'))
          Review(
            reviewId: review.read('id'),
            cardId: review.oneOf('card', cardIds),
            reviewedAt: review.time('reviewed_at'),
            rating: Rating.values.firstWhere(
              (rating) => rating.value == review['rating'],
              orElse: () => throw _wrong('rating'),
            ),
            state: review.cardState('state'),
            elapsedDays: review.read('elapsed_days'),
            scheduledDays: review.read('scheduled_days'),
          ),
      ],
    );
  }

  static Flashcard _cardFromJson(
    Map<String, dynamic> card,
    Map<String, dynamic> schedule,
    Set<String> deckIds,
  ) => Flashcard(
    cardId: card.read('id'),
    deckId: card.oneOf('deck', deckIds),
    front: card.read('front'),
    back: card.read('back'),
    tags: [
      for (final tag in card.read<List<dynamic>>('tags'))
        tag is String ? tag : throw _wrong('tags'),
    ],
    createdAt: card.time('created_at'),
    updatedAt: card.time('updated_at'),
    cardState: schedule.cardState('state'),
    dueDate: schedule.time('due'),
    lastReview: schedule['last_review'] == null
        ? null
        : schedule.time('last_review'),
    stability: schedule.read<num>('stability').toDouble(),
    difficulty: schedule.read<num>('difficulty').toDouble(),
    elapsedDays: schedule.read('elapsed_days'),
    scheduledDays: schedule.read('scheduled_days'),
    reps: schedule.read('reps'),
    lapses: schedule.read('lapses'),
    step: schedule.read('step'),
  );
}

FormatException _wrong(String field) =>
    FormatException('"$field" is missing or wrong');

/// Reads fields and throws a [FormatException] that names one that's wrong.
extension on Map<String, dynamic> {
  T read<T>(String field) => switch (this[field]) {
    final T value => value,
    _ => throw _wrong(field),
  };

  List<Map<String, dynamic>> objects(String field) => [
    for (final item in read<List<dynamic>>(field))
      item is Map<String, dynamic> ? item : throw _wrong(field),
  ];

  String oneOf(String field, Set<String> ids) => switch (this[field]) {
    final String id when ids.contains(id) => id,
    _ => throw _wrong(field),
  };

  DateTime time(String field) =>
      DateTime.tryParse(read(field)) ?? (throw _wrong(field));

  CardState cardState(String field) => CardState.values.firstWhere(
    (state) => state.index == this[field],
    orElse: () => throw _wrong(field),
  );
}

/// Why a file can't be restored, worded to follow "Can't restore this file: ".
class BackupException implements Exception {
  final String message;

  const BackupException(this.message);

  @override
  String toString() => message;
}
