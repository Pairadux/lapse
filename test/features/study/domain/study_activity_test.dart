import 'package:flutter_test/flutter_test.dart';
import 'package:lapse/features/study/domain/study_activity.dart';

void main() {
  final today = DateTime(2026, 3, 2);

  /// Activity with [reviews] on each of the days [daysAgo].
  StudyActivity activity(
    List<int> daysAgo, {
    int reviews = 10,
    int historyLimit = 10000,
  }) => StudyActivity(
    {
      for (final days in daysAgo)
        DateTime(today.year, today.month, today.day - days): reviews,
    },
    today: today,
    historyLimit: historyLimit,
  );

  test('counts days in a row, into the month before', () {
    final studied = activity([0, 1, 2, 3, 5, 6]);

    expect(studied.reviewsToday, 10);
    expect(studied.streak, 4);
  });

  test('a day that has no review yet does not end the streak', () {
    final studied = activity([1, 2]);

    expect(studied.reviewsToday, 0);
    expect(studied.streak, 2);
  });

  test('a day without reviews ends it', () {
    expect(activity([2, 3, 4]).streak, 0);
    expect(activity([0, 2, 3]).streak, 1);
  });

  test('ignores reviews from a clock that runs ahead', () {
    expect(activity([-1, 0, 1]).streak, 2);
    expect(activity([-1]).streak, 0);
  });

  test('may be longer only if it fills a history that was cut', () {
    expect(activity([0, 1, 2], historyLimit: 30).streakIsCut, isTrue);
    expect(activity([0, 1, 2], historyLimit: 31).streakIsCut, isFalse);
    expect(activity([0, 1, 3], historyLimit: 30).streakIsCut, isFalse);
    expect(activity([2, 3, 4], historyLimit: 30).streakIsCut, isFalse);
  });

  test('says so when the streak may be longer', () {
    expect(activity([0]).streakLabel, '1 day');
    expect(activity([0, 1, 2]).streakLabel, '3 days');
    expect(activity([0, 1, 2], historyLimit: 30).streakLabel, '3+ days');
  });

  test('is empty without any review', () {
    expect(activity([]).isEmpty, isTrue);
    expect(activity([]).streak, 0);
    expect(activity([9]).isEmpty, isFalse);
  });

  // Only fails where clocks change on these dates, so not in CI (UTC).
  test('a clock change does not end a streak', () {
    for (final day in [
      DateTime(2026, 3, 9), // US, spring
      DateTime(2026, 11, 2), // US, autumn
      DateTime(2026, 3, 30), // Europe, spring
    ]) {
      final studied = StudyActivity(
        {
          for (var days = 0; days < 4; days++)
            DateTime(day.year, day.month, day.day - days): 1,
        },
        today: day,
        historyLimit: 10000,
      );
      expect(studied.streak, 4, reason: '$day');
    }
  });
}
