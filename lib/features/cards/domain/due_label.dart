import 'package:lapse/core/utils/study_day.dart';
import 'package:lapse/features/cards/domain/due_rule.dart';
import 'package:lapse/features/cards/domain/flashcard.dart';

const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

/// When [card] comes up next, in a word or two for a narrow column: `New`,
/// `Due`, `Today`, `Tomorrow` or `Jan 3`. A date too far off to tell its year
/// from the month says the year instead of the day: `Jan 2028`.
///
/// `Today` is for learning cards, which come back after minutes. All others
/// are due from the start of their day.
String dueLabel(Flashcard card, {required DateTime now}) {
  if (card.cardState == CardState.newCard) return 'New';
  if (DueRule(now).isDue(card)) return 'Due';

  final day = StudyDay.of(card.dueDate);
  final month = _months[day.month - 1];
  return switch (StudyDay.daysBetween(StudyDay.of(now), day)) {
    0 => 'Today',
    1 => 'Tomorrow',
    < 300 => '$month ${day.day}',
    _ => '$month ${day.year}',
  };
}
