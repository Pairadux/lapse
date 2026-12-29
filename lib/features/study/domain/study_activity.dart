import 'package:lapse/core/utils/count_label.dart';

/// How much was studied today, and for how many days in a row.
class StudyActivity {
  final int reviewsToday;

  /// How many study days in a row have a review. Today only counts once it has
  /// one: until then, this is the streak up to yesterday.
  final int streak;

  /// Whether the streak may be longer, because it goes back as far as the
  /// history does and older reviews were dropped.
  final bool streakIsCut;

  /// Whether nothing was ever studied.
  final bool isEmpty;

  /// [reviewsByDay] holds how many reviews each study day has, leaving out days
  /// without any. The history keeps only the newest [historyLimit] reviews.
  factory StudyActivity(
    Map<DateTime, int> reviewsByDay, {
    required DateTime today,
    required int historyLimit,
  }) {
    var streak = 0;
    var day = reviewsByDay.containsKey(today) ? today : _dayBefore(today);
    while (reviewsByDay.containsKey(day)) {
      streak++;
      day = _dayBefore(day);
    }
    final total = reviewsByDay.values.fold(0, (a, b) => a + b);
    return StudyActivity._(
      reviewsToday: reviewsByDay[today] ?? 0,
      streak: streak,
      streakIsCut:
          streak > 0 &&
          total >= historyLimit &&
          !reviewsByDay.keys.any((other) => other.isBefore(day)),
      isEmpty: reviewsByDay.isEmpty,
    );
  }

  const StudyActivity._({
    required this.reviewsToday,
    required this.streak,
    required this.streakIsCut,
    required this.isEmpty,
  });

  /// [streak] in words: `1 day`, or `50+ days` if it may be longer.
  String get streakLabel =>
      streakIsCut ? '$streak+ days' : countLabel(streak, 'day');

  static DateTime _dayBefore(DateTime day) =>
      DateTime(day.year, day.month, day.day - 1);
}
