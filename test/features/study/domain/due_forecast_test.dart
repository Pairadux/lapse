import 'package:flutter_test/flutter_test.dart';
import 'package:lapse/features/study/domain/due_forecast.dart';

void main() {
  final today = DateTime(2026, 6, 15);

  test('counts overdue cards as due today', () {
    final forecast = DueForecast({
      DateTime(2026, 6, 1): 2,
      today: 3,
      DateTime(2026, 6, 16): 4,
    }, today: today);

    expect(forecast.countOn(0), 5);
    expect(forecast.countOn(1), 4);
    expect(forecast.countOn(2), 0);
  });

  // Only fails where clocks change on these dates, so not in CI (UTC).
  test('a clock change does not move cards to another day', () {
    for (final (start, due) in [
      (DateTime(2026, 3, 7), DateTime(2026, 3, 9)), // US, spring
      (DateTime(2026, 10, 31), DateTime(2026, 11, 2)), // US, autumn
      (DateTime(2026, 3, 28), DateTime(2026, 3, 30)), // Europe, spring
    ]) {
      final forecast = DueForecast({due: 1}, today: start);

      expect(forecast.countOn(2), 1, reason: 'from $start to $due');
    }
  });

  test('shows a week at least, and no more than it needs', () {
    expect(DueForecast({today: 1}, today: today).lastDay, 7);
    expect(
      DueForecast({DateTime(2026, 6, 25): 1}, today: today).lastDay,
      12,
      reason: 'some room after day 10',
    );
  });

  test('stops at 30 days and counts the rest', () {
    final forecast = DueForecast({
      DateTime(2026, 7, 15): 1, // day 30
      DateTime(2026, 7, 16): 2, // day 31
      DateTime(2027, 6, 15): 3,
    }, today: today);

    expect(forecast.lastDay, 30);
    expect(forecast.countOn(30), 1);
    expect(forecast.laterCount, 5);
  });

  test('knows the next day with cards, however far off', () {
    final far = DueForecast({DateTime(2027, 6, 15): 3}, today: today);
    expect(far.next, (day: 365, count: 3));
    expect(far.dateOf(365), DateTime(2027, 6, 15));

    final soon = DueForecast({
      DateTime(2026, 6, 20): 2,
      DateTime(2026, 6, 17): 1,
    }, today: today);
    expect(soon.next, (day: 2, count: 1));
    expect(DueForecast(const {}, today: today).next, isNull);
  });

  test('is empty only without cards', () {
    expect(DueForecast(const {}, today: today).isEmpty, isTrue);
    expect(
      DueForecast({DateTime(2027): 1}, today: today).isEmpty,
      isFalse,
      reason: 'a card due later is still a card',
    );
  });
}
