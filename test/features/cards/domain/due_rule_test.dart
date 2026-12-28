import 'package:flutter_test/flutter_test.dart';
import 'package:lapse/features/cards/domain/due_rule.dart';
import 'package:lapse/features/cards/domain/flashcard.dart';

void main() {
  final monday8am = DateTime(2026, 6, 15, 8);

  bool isDue(CardState state, DateTime dueDate, {DateTime? at}) =>
      DueRule(at ?? monday8am).isDue(
        Flashcard.newCard(
          deckId: 'deck',
          front: 'Q',
          back: 'A',
        ).copyWith(cardState: state, dueDate: dueDate),
      );

  test('a review is due all day, until 4am the next morning', () {
    const review = CardState.review;

    expect(isDue(review, DateTime(2026, 6, 14, 20)), isTrue);
    expect(isDue(review, DateTime(2026, 6, 15, 20)), isTrue);
    expect(isDue(review, DateTime(2026, 6, 16, 3, 59)), isTrue);
    expect(isDue(review, DateTime(2026, 6, 16, 4)), isFalse);
  });

  test('a late session does not bring in the next day', () {
    final tuesday1am = DateTime(2026, 6, 16, 1);
    final tuesday9am = DateTime(2026, 6, 16, 9);

    expect(isDue(CardState.review, tuesday9am, at: tuesday1am), isFalse);
    expect(
      isDue(CardState.review, tuesday9am, at: DateTime(2026, 6, 16, 4)),
      isTrue,
    );
  });

  test('a card in learning waits for its exact time', () {
    for (final state in [CardState.learning, CardState.relearning]) {
      expect(isDue(state, monday8am), isTrue, reason: '$state');
      expect(
        isDue(state, monday8am.add(const Duration(minutes: 1))),
        isFalse,
        reason: '$state',
      );
    }
  });
}
