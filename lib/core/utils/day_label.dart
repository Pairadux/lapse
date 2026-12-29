import 'package:lapse/core/utils/study_day.dart';

const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

/// Whether a day this many days away needs its year to be clear.
bool isFarOff(int days) => days >= 300;

/// [day] in a word or two, seen from [today], both study days: `Today` (or
/// before), `Tomorrow` or `Jan 3`. A date too far off to tell its year from the
/// month says the year instead of the day: `Jan 2028`.
String dayLabel(DateTime day, {required DateTime today}) {
  final days = StudyDay.daysBetween(today, day);
  final month = _months[day.month - 1];
  if (days <= 0) return 'Today';
  if (days == 1) return 'Tomorrow';
  return isFarOff(days) ? '$month ${day.year}' : '$month ${day.day}';
}
