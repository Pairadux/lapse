import 'package:lapse/core/utils/day_label.dart';
import 'package:lapse/core/utils/study_day.dart';
import 'package:lapse/features/cards/domain/due_rule.dart';
import 'package:lapse/features/cards/domain/flashcard.dart';

/// When [card] comes up next, in a word or two for a narrow column: `New`,
/// `Due`, or a [dayLabel].
///
/// `Today` is for learning cards, which come back after minutes. All others
/// are due from the start of their day.
String dueLabel(Flashcard card, {required DateTime now}) {
  if (card.cardState == CardState.newCard) return 'New';
  if (DueRule(now).isDue(card)) return 'Due';
  return dayLabel(StudyDay.of(card.dueDate), today: StudyDay.of(now));
}
