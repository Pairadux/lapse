/// Days as studying counts them: they change at 4am local time rather than at
/// midnight, so a late session still belongs to the day it started on.
///
/// A study day is written as the calendar date it starts on, at midnight.
abstract final class StudyDay {
  static const rolloverHour = 4;

  /// The study day that [time] falls in.
  static DateTime of(DateTime time) {
    final local = time.toLocal();
    final isBeforeRollover = local.hour < rolloverHour;
    return DateTime(
      local.year,
      local.month,
      isBeforeRollover ? local.day - 1 : local.day,
    );
  }

  /// What [of] gives for the time in [column], as a date in a query.
  static String sqlOf(String column) =>
      "DATE($column, 'localtime', '-$rolloverHour hours')";

  /// When the study day that [time] falls in started.
  static DateTime startOf(DateTime time) {
    final day = of(time);
    return DateTime(day.year, day.month, day.day, rolloverHour);
  }

  /// When the study day that [time] falls in ends and the next one starts.
  static DateTime endOf(DateTime time) {
    final day = of(time);
    return DateTime(day.year, day.month, day.day + 1, rolloverHour);
  }

  /// When the clock shows [hour]:[minute] during the study day [day]. Before
  /// 4am, that's on the next calendar date.
  static DateTime timeOn(DateTime day, int hour, int minute) => DateTime(
    day.year,
    day.month,
    hour < rolloverHour ? day.day + 1 : day.day,
    hour,
    minute,
  );

  /// How many days [to] is after [from], both study days.
  ///
  /// Compares the dates in UTC, where every day has 24 hours. Local days can
  /// have 23, which would round down to a day less.
  static int daysBetween(DateTime from, DateTime to) => DateTime.utc(
    to.year,
    to.month,
    to.day,
  ).difference(DateTime.utc(from.year, from.month, from.day)).inDays;
}
