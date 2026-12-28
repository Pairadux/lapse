import 'package:flutter_test/flutter_test.dart';
import 'package:lapse/core/utils/study_day.dart';

void main() {
  test('a study day runs from 4am to 4am', () {
    final monday = DateTime(2026, 6, 15);

    expect(StudyDay.of(DateTime(2026, 6, 15, 3, 59)), DateTime(2026, 6, 14));
    expect(StudyDay.of(DateTime(2026, 6, 15, 4)), monday);
    expect(StudyDay.of(DateTime(2026, 6, 15, 23, 59)), monday);
    expect(StudyDay.of(DateTime(2026, 6, 16, 3, 59)), monday);
  });

  test('goes by local time, whichever way the time is written', () {
    final time = DateTime(2026, 6, 15, 2);

    expect(StudyDay.of(time.toUtc()), StudyDay.of(time));
  });

  test('starts at the last 4am', () {
    final start = DateTime(2026, 6, 15, 4);

    expect(StudyDay.startOf(start), start);
    expect(StudyDay.startOf(DateTime(2026, 6, 15, 20)), start);
    expect(StudyDay.startOf(DateTime(2026, 6, 16, 1)), start);
  });

  test('ends at the next 4am', () {
    final end = DateTime(2026, 6, 16, 4);

    expect(StudyDay.endOf(DateTime(2026, 6, 15, 4)), end);
    expect(StudyDay.endOf(DateTime(2026, 6, 15, 20)), end);
    expect(StudyDay.endOf(DateTime(2026, 6, 16, 1)), end);
  });

  test('carries over into another month and year', () {
    expect(StudyDay.of(DateTime(2027, 1, 1, 1)), DateTime(2026, 12, 31));
    expect(StudyDay.endOf(DateTime(2026, 12, 31, 20)), DateTime(2027, 1, 1, 4));
  });

  test('a time before 4am comes at the end of a study day', () {
    final monday = DateTime(2026, 6, 15);

    expect(StudyDay.timeOn(monday, 9, 30), DateTime(2026, 6, 15, 9, 30));
    expect(StudyDay.timeOn(monday, 4, 0), DateTime(2026, 6, 15, 4));
    expect(StudyDay.timeOn(monday, 1, 0), DateTime(2026, 6, 16, 1));
  });

  test('counts the days between two study days', () {
    final monday = DateTime(2026, 6, 15);

    expect(StudyDay.daysBetween(monday, monday), 0);
    expect(StudyDay.daysBetween(monday, DateTime(2026, 6, 18)), 3);
    expect(StudyDay.daysBetween(monday, DateTime(2026, 6, 14)), -1);
  });

  // Only fails where clocks change on these dates, so not in CI (UTC).
  test('a clock change does not lose a day', () {
    for (final (from, to) in [
      (DateTime(2026, 3, 7), DateTime(2026, 3, 9)), // US, spring
      (DateTime(2026, 10, 31), DateTime(2026, 11, 2)), // US, autumn
      (DateTime(2026, 3, 28), DateTime(2026, 3, 30)), // Europe, spring
    ]) {
      expect(StudyDay.daysBetween(from, to), 2, reason: 'from $from to $to');
    }
  });
}
