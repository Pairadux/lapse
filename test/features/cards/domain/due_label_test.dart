import 'package:flutter_test/flutter_test.dart';
import 'package:lapse/features/cards/domain/due_label.dart';
import 'package:lapse/features/cards/domain/flashcard.dart';

void main() {
  // A Tuesday afternoon near the end of the year.
  final now = DateTime(2026, 12, 29, 15);

  String label(
    DateTime due, {
    CardState state = CardState.review,
    DateTime? at,
  }) => dueLabel(
    Flashcard.newCard(
      deckId: 'd1',
      front: 'f',
      back: 'b',
    ).copyWith(cardState: state, dueDate: due.toUtc()),
    now: at ?? now,
  );

  test('a card that was never studied is new, whatever its date', () {
    expect(label(DateTime(2026, 12, 1), state: CardState.newCard), 'New');
  });

  test('a card is due from the start of its day, and stays due', () {
    expect(label(DateTime(2026, 12, 29, 23)), 'Due');
    expect(label(DateTime(2026, 11, 3)), 'Due');
  });

  test('a learning card is due to the minute', () {
    final inTenMinutes = now.add(const Duration(minutes: 10));
    expect(label(inTenMinutes, state: CardState.learning), 'Today');
    expect(label(inTenMinutes, state: CardState.relearning), 'Today');
    expect(label(now, state: CardState.learning), 'Due');
  });

  test('days change at 4am, like everywhere else', () {
    expect(label(DateTime(2026, 12, 30, 3, 59)), 'Due');
    expect(label(DateTime(2026, 12, 30, 4)), 'Tomorrow');
    expect(label(DateTime(2026, 12, 31, 3, 59)), 'Tomorrow');
    expect(label(DateTime(2026, 12, 31, 4)), 'Dec 31');

    final lateAtNight = DateTime(2026, 12, 30, 1);
    expect(label(DateTime(2026, 12, 30, 12), at: lateAtNight), 'Tomorrow');
  });

  test('a date most of a year away says its year', () {
    expect(label(DateTime(2027, 1, 3, 12)), 'Jan 3');
    expect(label(DateTime(2027, 10, 1, 12)), 'Oct 1');
    expect(label(DateTime(2027, 12, 29, 12)), 'Dec 2027');
    expect(label(DateTime(2029, 3, 5, 12)), 'Mar 2029');
  });
}
