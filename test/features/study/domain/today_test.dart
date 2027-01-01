import 'package:flutter_test/flutter_test.dart';
import 'package:lapse/features/study/domain/due_forecast.dart';
import 'package:lapse/features/study/domain/study_activity.dart';
import 'package:lapse/features/study/domain/today.dart';

void main() {
  final day = DateTime(2026, 12, 29);

  /// Today with cards due by how many days away they are.
  Today today({
    int cards = 50,
    int due = 0,
    int fresh = 0,
    int reviews = 30,
    Map<int, int> dueInDays = const {},
  }) => Today(
    cardCount: cards,
    dueCount: due,
    newCount: fresh,
    newWaiting: 30,
    extraNewCards: 20,
    activity: StudyActivity(
      {if (reviews > 0) day: reviews},
      today: day,
      historyLimit: 10000,
    ),
    forecast: DueForecast({
      for (final MapEntry(key: days, value: count) in dueInDays.entries)
        DateTime(day.year, day.month, day.day + days): count,
    }, today: day),
  );

  test('says what is left to study', () {
    for (final (due, fresh, headline, detail) in [
      (13, 20, '13 cards are fading', 'Plus 20 new ones'),
      (1, 1, '1 card is fading', 'Plus 1 new one'),
      (13, 0, '13 cards are fading', null),
      (0, 20, '20 new cards to learn', null),
      (0, 1, '1 new card to learn', null),
    ]) {
      final left = today(due: due, fresh: fresh);
      expect(left.isDone, isFalse);
      expect(left.toStudy, due + fresh);
      expect((left.headline, left.detail), (headline, detail));
    }
  });

  test('says when the next cards come up', () {
    for (final (dueInDays, detail) in [
      ({1: 5, 9: 2}, '5 cards come back tomorrow'),
      ({5: 1}, '1 card comes back on Jan 3'),
      ({400: 2}, '2 cards come back in Feb 2028'),
      // Learning cards that still have minutes to go.
      ({0: 2, 1: 5}, '2 cards come back later today'),
      (<int, int>{}, null),
    ]) {
      final done = today(dueInDays: dueInDays);
      expect(done.isDone, isTrue);
      expect((done.headline, done.detail), ("You're done for today", detail));
    }
  });

  test('does not praise a day without studying', () {
    expect(today(reviews: 0).headline, 'Nothing to study today');
  });

  test('is not done without any cards', () {
    final empty = today(cards: 0, reviews: 0);
    expect(empty.isDone, isFalse);
    expect(empty.headline, 'No cards yet');
    expect(empty.detail, 'Add some to start studying');
  });
}
