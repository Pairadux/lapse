import 'dart:math';

import 'package:lapse/core/utils/study_day.dart';

/// How many cards come due on each of the next days.
class DueForecast {
  static const _minDays = 7;

  /// Intervals grow to years, and a chart that long is unreadable.
  static const _maxDays = 30;

  /// The last day to show, counted from today (0).
  final int lastDay;

  /// The study day that the others are counted from.
  final DateTime today;

  final Map<int, int> _countsByDay;

  /// [countsByDate] holds how many cards are due on each study day.
  /// Overdue cards count as due [today].
  factory DueForecast(
    Map<DateTime, int> countsByDate, {
    required DateTime today,
  }) {
    final countsByDay = <int, int>{};
    for (final MapEntry(key: date, value: count) in countsByDate.entries) {
      final day = max(0, StudyDay.daysBetween(today, date));
      countsByDay[day] = (countsByDay[day] ?? 0) + count;
    }
    // Leaves some room after the last card.
    final farthest = countsByDay.keys.fold(0, max);
    final lastDay = (farthest * 1.2).ceil().clamp(_minDays, _maxDays);
    return DueForecast._(countsByDay, lastDay, today);
  }

  const DueForecast._(this._countsByDay, this.lastDay, this.today);

  bool get isEmpty => _countsByDay.isEmpty;

  /// How many cards are due [day] days from today.
  int countOn(int day) => _countsByDay[day] ?? 0;

  /// The study day that is [day] days from today.
  DateTime dateOf(int day) =>
      DateTime(today.year, today.month, today.day + day);

  /// The first day with cards due, however far off, or null without any cards.
  ({int day, int count})? get next {
    if (isEmpty) return null;
    final day = _countsByDay.keys.reduce(min);
    return (day: day, count: countOn(day));
  }

  /// How many cards are due after [lastDay].
  int get laterCount => [
    for (final MapEntry(key: day, value: count) in _countsByDay.entries)
      if (day > lastDay) count,
  ].fold(0, (a, b) => a + b);
}
