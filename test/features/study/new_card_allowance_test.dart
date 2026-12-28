import 'package:flutter_test/flutter_test.dart';
import 'package:lapse/core/database/database_helper.dart';
import 'package:lapse/features/cards/domain/flashcard.dart';
import 'package:lapse/features/study/application/new_card_allowance.dart';
import 'package:lapse/features/study/data/review_repository.dart';
import 'package:lapse/features/study/domain/rating.dart';
import 'package:lapse/features/study/domain/review.dart';
import 'package:path/path.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  const dbName = 'new_card_allowance_test.db';
  Future<String> dbPath() async => join(await getDatabasesPath(), dbName);

  late DatabaseHelper dbHelper;
  late ReviewRepository reviews;

  setUp(() async {
    await deleteDatabase(await dbPath());
    dbHelper = DatabaseHelper.forTesting(dbName: dbName);
    reviews = ReviewRepository(dbHelper: dbHelper);

    // Reviews here belong to cards that don't exist.
    final db = await dbHelper.database;
    await db.execute('PRAGMA foreign_keys = OFF');
  });

  tearDown(() async {
    await dbHelper.close();
    await deleteDatabase(await dbPath());
  });

  Future<Review> review(
    String cardId,
    DateTime time, {
    CardState state = CardState.newCard,
  }) async {
    final review = Review(
      cardId: cardId,
      reviewedAt: time,
      rating: Rating.good,
      scheduledDays: 0,
      elapsedDays: 0,
      state: state,
    );
    await reviews.addReview(review);
    return review;
  }

  /// What's left on Monday at 8pm, or at [time].
  Future<int> left({int perDay = 20, DateTime? time}) => NewCardAllowance(
    reviewRepository: reviews,
    perDay: Future.value(perDay),
    clock: () => time ?? DateTime(2026, 6, 15, 20),
  ).leftToday();

  test('counts the cards started since 4am', () async {
    await review('last night', DateTime(2026, 6, 15, 3, 59));
    await review('morning', DateTime(2026, 6, 15, 4));
    await review('evening', DateTime(2026, 6, 15, 19));

    expect(await left(), 18);
    expect(await left(time: DateTime(2026, 6, 16, 1)), 18);
    expect(await left(time: DateTime(2026, 6, 16, 4)), 20);
  });

  test('counts each card once, and only its first review', () async {
    final time = DateTime(2026, 6, 15, 12);
    await review('a', time);
    await review('a', time, state: CardState.learning);
    await review('b', time, state: CardState.review);
    // Started on another device too, while both were offline.
    await review('a', time.add(const Duration(minutes: 5)));

    expect(await left(), 19);
  });

  test('an undone rating gives the card back', () async {
    final undone = await review('a', DateTime(2026, 6, 15, 12));
    expect(await left(), 19);

    await reviews.delete(undone.reviewId);

    expect(await left(), 20);
  });

  test('is never negative', () async {
    await review('a', DateTime(2026, 6, 15, 12));
    await review('b', DateTime(2026, 6, 15, 12));

    expect(await left(perDay: 1), 0);
  });
}
