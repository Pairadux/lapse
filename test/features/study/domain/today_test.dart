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

  test('counts what is left to study', () {
    final both = today(due: 41, fresh: 10);
    expect(both.isDone, isFalse);
    expect(
      (both.headline, both.detail),
      ('51 cards to study', '41 due, 10 new'),
    );

    final one = today(fresh: 1);
    expect((one.headline, one.detail), ('1 card to study', '1 new'));
  });

  test('says when the next cards come up', () {
    for (final (dueInDays, detail) in [
      ({1: 5, 9: 2}, 'Next: 5 cards tomorrow'),
      ({5: 1}, 'Next: 1 card on Jan 3'),
      ({400: 2}, 'Next: 2 cards in Feb 2028'),
      // Learning cards that still have minutes to go.
      ({0: 2, 1: 5}, 'Next: 2 cards later today'),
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
