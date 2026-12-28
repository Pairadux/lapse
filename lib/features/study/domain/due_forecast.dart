import 'dart:math';

/// How many cards come due on each of the next days, for the stats chart.
class DueForecast {
  static const _minDays = 7;

  /// Intervals grow to years, and a chart that long is unreadable.
  static const _maxDays = 30;

  /// The last day to show, counted from today (0).
  final int lastDay;

  final Map<int, int> _countsByDay;

  /// [countsByDate] holds how many cards are due on each calendar date.
  /// Overdue cards count as due [today].
  factory DueForecast(
    Map<DateTime, int> countsByDate, {
    required DateTime today,
  }) {
    final countsByDay = <int, int>{};
    for (final MapEntry(key: date, value: count) in countsByDate.entries) {
      final day = max(0, _daysBetween(today, date));
      countsByDay[day] = (countsByDay[day] ?? 0) + count;
    }
    // Leaves some room after the last card.
    final farthest = countsByDay.keys.fold(0, max);
    final lastDay = (farthest * 1.2).ceil().clamp(_minDays, _maxDays);
    return DueForecast._(countsByDay, lastDay);
  }

  const DueForecast._(this._countsByDay, this.lastDay);

  bool get isEmpty => _countsByDay.isEmpty;

  /// How many cards are due [day] days from today.
  int countOn(int day) => _countsByDay[day] ?? 0;

  /// How many cards are due after [lastDay].
  int get laterCount => [
    for (final MapEntry(key: day, value: count) in _countsByDay.entries)
      if (day > lastDay) count,
  ].fold(0, (a, b) => a + b);

  /// Compares the dates in UTC, where every day has 24 hours. Local days can
  /// have 23, which would round down to a day less.
  static int _daysBetween(DateTime from, DateTime to) => DateTime.utc(
    to.year,
    to.month,
    to.day,
  ).difference(DateTime.utc(from.year, from.month, from.day)).inDays;
}
