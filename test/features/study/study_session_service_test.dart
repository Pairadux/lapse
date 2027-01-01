import 'package:flutter_test/flutter_test.dart';
import 'package:lapse/features/study/application/study_session_service.dart';
import 'package:lapse/features/cards/domain/flashcard.dart';
import 'package:lapse/features/study/domain/rating.dart';
import 'package:lapse/features/study/domain/study_session.dart';

void main() {
  group('StudySessionResult', () {
    test('packages updated card, review, and session', () {
      // Arrange: create a sample card, session, and rating
      final card = Flashcard(
        cardId: 'test-id',
        front: 'Front',
        back: 'Back',
        deckId: 'deck-1',
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
        isDeleted: false,
        dueDate: DateTime.now(),
        stability: 0.0,
        difficulty: 0.0,
        elapsedDays: 0,
        scheduledDays: 0,
        reps: 0,
        lapses: 0,
        lastReview: null,
        cardState: CardState.newCard,
      );

      final session = StudySession(
        deckId: 'deck-1',
        cards: [card],
        currentIndex: 0,
        completedReviews: [],
        startedAt: DateTime.now(),
        againCount: 0,
        hardCount: 0,
        goodCount: 0,
        easyCount: 0,
      );

      final rating = Rating.good;
      final service = StudySessionService();

      final result = service.rateCard(session, card, rating);

      expect(result.updatedCard, isNotNull);
      expect(result.updatedCard.cardId, equals(card.cardId));
      expect(result.updatedCard.reps, greaterThan(card.reps));
      expect(result.updatedCard.cardState, equals(CardState.learning));

      expect(result.review, isNotNull);
      expect(result.review.cardId, equals(card.cardId));
      expect(result.review.rating, equals(rating));
      expect(result.review.reviewedAt.isAfter(card.updatedAt), isTrue);

      expect(result.session, isNotNull);
      expect(result.session.deckId, equals(session.deckId));
      expect(result.session.currentIndex, equals(session.currentIndex + 1));
      expect(
        result.session.completedReviews.length,
        equals(session.completedReviews.length + 1),
      );
      expect(result.session.goodCount, equals(session.goodCount + 1));
    });
  });

  group('StudySessionService', () {
    test('startSession initializes session correctly', () {
      final service = StudySessionService();
      final card = Flashcard(
        cardId: 'test-id',
        deckId: 'deck-1',
        front: 'Front',
        back: 'Back',
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
        isDeleted: false,
        dueDate: DateTime.now(),
        stability: 0.0,
        difficulty: 0.0,
        elapsedDays: 0,
        scheduledDays: 0,
        reps: 0,
        lapses: 0,
        lastReview: null,
        cardState: CardState.newCard,
      );
      final session = service.startSession('deck-1', [card]);
      expect(session.deckId, 'deck-1');
      expect(session.cards.length, 1);
      expect(session.currentIndex, 0);
      expect(session.completedReviews, isEmpty);
    });

    for (var rating in Rating.values) {
      test('rateCard increments correct counter for $rating', () {
        final service = StudySessionService();
        final card = Flashcard(
          cardId: 'test-id',
          deckId: 'deck-1',
          front: 'Front',
          back: 'Back',
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
          isDeleted: false,
          dueDate: DateTime.now(),
          stability: 0.0,
          difficulty: 0.0,
          elapsedDays: 0,
          scheduledDays: 0,
          reps: 0,
          lapses: 0,
          lastReview: null,
          cardState: CardState.newCard,
        );
        final session = service.startSession('deck-1', [card]);
        final result = service.rateCard(session, card, rating);
        expect(result.updatedCard, isNotNull);
        expect(result.review, isNotNull);
        expect(result.session, isNotNull);

        // Check correct counter increment
        if (rating == Rating.again) {
          expect(result.session.againCount, 1);
        } else if (rating == Rating.hard) {
          expect(result.session.hardCount, 1);
        } else if (rating == Rating.good) {
          expect(result.session.goodCount, 1);
        } else if (rating == Rating.easy) {
          expect(result.session.easyCount, 1);
        }
      });
    }

    test('empty session is immediately complete', () {
      final service = StudySessionService();
      final session = service.startSession('deck-1', []);

      expect(session.isComplete, isTrue);
    });
  });

  group('learning steps', () {
    // FSRS schedules from the real time of each rating; the injected clock
    // decides which cards count as due when the next card is picked.
    late DateTime now;
    late StudySessionService service;

    setUp(() {
      now = DateTime.now();
      service = StudySessionService(clock: () => now);
    });

    Flashcard card(
      String id, {
      CardState state = CardState.newCard,
      Duration dueAgo = const Duration(minutes: 1),
    }) {
      final created = DateTime.now().subtract(const Duration(days: 30));
      return Flashcard(
        cardId: id,
        deckId: 'deck-1',
        front: id,
        back: id,
        createdAt: created,
        updatedAt: created,
        dueDate: DateTime.now().subtract(dueAgo),
        stability: state == CardState.newCard ? 0.0 : 5.0,
        difficulty: state == CardState.newCard ? 0.0 : 5.0,
        elapsedDays: 0,
        scheduledDays: 0,
        reps: state == CardState.newCard ? 0 : 3,
        lapses: 0,
        lastReview: state == CardState.newCard ? null : created,
        cardState: state,
        step: state == CardState.learning ? 0 : null,
      );
    }

    List<String> upcomingIds(StudySession session) =>
        session.cards.skip(session.currentIndex).map((c) => c.cardId).toList();

    test('an Again card waits out its step while other cards are due', () {
      final session = service.startSession('deck-1', [
        card('a'),
        card('b'),
        card('c'),
      ]);

      final result = service.rateCard(
        session,
        session.currentCard!,
        Rating.again,
      );

      expect(upcomingIds(result.session), ['b', 'c', 'a']);
    });

    test(
      'a learning card comes back once its step has passed, ahead of the queue',
      () {
        var session = service.startSession('deck-1', [
          card('a'),
          card('b'),
          card('c'),
        ]);
        session = service
            .rateCard(session, session.currentCard!, Rating.again)
            .session;

        now = DateTime.now().add(const Duration(minutes: 2));
        session = service
            .rateCard(session, session.currentCard!, Rating.good)
            .session;

        expect(upcomingIds(session), ['a', 'c', 'b']);
      },
    );

    test('shows a waiting card early when nothing else is due', () {
      final session = service.startSession('deck-1', [card('a')]);

      final result = service.rateCard(
        session,
        session.currentCard!,
        Rating.again,
      );

      expect(result.session.isComplete, isFalse);
      expect(result.session.currentCard!.cardId, 'a');
      expect(result.session.currentCard!.dueDate.isAfter(now), isTrue);
    });

    test('ends when the cards left are due beyond the learn-ahead limit', () {
      // Good puts a new card on its 10-minute step from the real time; moving
      // the clock back 15 minutes puts that step 25 minutes away.
      now = DateTime.now().subtract(const Duration(minutes: 15));
      final session = service.startSession('deck-1', [
        card('a', dueAgo: const Duration(minutes: 20)),
      ]);

      final result = service.rateCard(
        session,
        session.currentCard!,
        Rating.good,
      );

      expect(result.session.isComplete, isTrue);
    });

    test('graduated cards leave the session', () {
      final session = service.startSession('deck-1', [card('a')]);

      final result = service.rateCard(
        session,
        session.currentCard!,
        Rating.easy,
      );

      expect(result.updatedCard.cardState, CardState.review);
      expect(result.session.isComplete, isTrue);
    });

    test('reviews due later today come before a card waiting out its step', () {
      // The clock is fixed because a review is due until 4am, which could be
      // minutes away.
      now = DateTime(2026, 6, 15, 8);
      final waiting = card(
        'waiting',
        state: CardState.learning,
      ).copyWith(dueDate: now.add(const Duration(minutes: 5)));
      final tonight = card(
        'tonight',
        state: CardState.review,
      ).copyWith(dueDate: DateTime(2026, 6, 15, 20));

      final session = service.startSession('deck-1', [waiting, tonight]);

      expect(upcomingIds(session), ['tonight', 'waiting']);
    });

    test('startSession puts due learning cards before other due cards', () {
      final session = service.startSession('deck-1', [
        card(
          'review',
          state: CardState.review,
          dueAgo: const Duration(days: 1),
        ),
        card('learning', state: CardState.learning),
      ]);

      expect(upcomingIds(session), ['learning', 'review']);
    });

    test('an edit reaches every copy of a card, but not its schedule', () {
      var session = service.startSession('deck-1', [card('a'), card('b')]);
      session = service
          .rateCard(session, session.currentCard!, Rating.again)
          .session;
      expect(session.cards.map((c) => c.cardId), ['a', 'b', 'a']);
      final scheduled = session.cards.last;

      final edited = service.applyEdit(
        session,
        card('a').copyWith(front: 'F', back: 'B', tags: ['verb'], reps: 9),
      );

      expect(edited.cards.map((c) => c.front), ['F', 'b', 'F']);
      expect(
        edited.cards.last,
        scheduled.copyWith(front: 'F', back: 'B', tags: ['verb']),
      );
    });

    test('a removed card leaves only what was already studied', () {
      var session = service.startSession('deck-1', [card('a'), card('b')]);
      session = service
          .rateCard(session, session.currentCard!, Rating.again)
          .session;

      final left = service.removeCard(session, 'a');
      expect(left.currentIndex, 1);
      expect(upcomingIds(left), ['b']);

      expect(service.removeCard(left, 'b').isComplete, isTrue);
    });

    test('a card that comes back is not unseen again', () {
      var session = service.startSession('deck-1', [
        for (final id in ['a', 'b', 'c']) card(id),
      ]);
      expect(session.unseen, 3);

      session = service
          .rateCard(session, session.currentCard!, Rating.again)
          .session;
      expect(session.cards, hasLength(4));
      expect(session.unseen, 2);
      expect(service.removeCard(session, 'b').unseen, 1);
    });

    test("a deleted card's ratings no longer count", () {
      var session = service.startSession('deck-1', [card('a'), card('b')]);
      for (final rating in [Rating.again, Rating.easy]) {
        session = service
            .rateCard(session, session.currentCard!, rating)
            .session;
      }

      expect(
        service
            .removeCard(session, 'a')
            .completedReviews
            .map((review) => review.cardId),
        ['b'],
      );
    });
  });
}
