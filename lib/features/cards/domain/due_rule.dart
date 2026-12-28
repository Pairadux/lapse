import 'package:lapse/core/database/database_constants.dart';
import 'package:lapse/core/utils/study_day.dart';
import 'package:lapse/features/cards/domain/flashcard.dart';

/// Which cards are due at a given time, for cards already loaded ([isDue])
/// and in queries ([sql] with [sqlArgs]).
///
/// A card is due from the start of the study day its due date falls in, so a
/// day's reviews are all there at once. Learning cards come back after minutes
/// instead, so they wait for their exact time.
class DueRule {
  final DateTime _now;
  final DateTime _dayEnd;

  DueRule(DateTime now) : _now = now, _dayEnd = StudyDay.endOf(now);

  bool isDue(Flashcard card) => card.isLearning
      ? !card.dueDate.isAfter(_now)
      : card.dueDate.isBefore(_dayEnd);

  /// The condition for a due row of [table], the cards table or its alias.
  static String sql([String table = DatabaseConstants.tableCards]) {
    final learningStates = [
      for (final state in CardState.values)
        if (state.isLearning) state.index,
    ].join(', ');
    return '($table.${DatabaseConstants.colDueDate} < ? '
        'AND ($table.${DatabaseConstants.colCardState} NOT IN ($learningStates) '
        'OR $table.${DatabaseConstants.colDueDate} <= ?))';
  }

  /// The values for the placeholders in [sql], in order.
  List<String> get sqlArgs => [
    _dayEnd.toUtc().toIso8601String(),
    _now.toUtc().toIso8601String(),
  ];
}
