import 'package:lapse/core/utils/count_label.dart';
import 'package:lapse/core/utils/day_label.dart';
import 'package:lapse/features/study/domain/due_forecast.dart';
import 'package:lapse/features/study/domain/study_activity.dart';

/// Where studying stands today, over all decks, and how the home screen puts
/// it.
class Today {
  final int cardCount;
  final int dueCount;

  /// New cards still to start today, within the daily limit.
  final int newCount;

  /// All cards that were never studied.
  final int newWaiting;

  /// How many new cards to offer once there's nothing left to study.
  final int extraNewCards;

  final StudyActivity activity;
  final DueForecast forecast;

  const Today({
    required this.cardCount,
    required this.dueCount,
    required this.newCount,
    required this.newWaiting,
    required this.extraNewCards,
    required this.activity,
    required this.forecast,
  });

  int get _toStudy => dueCount + newCount;

  /// Whether nothing is left to study, though there are cards.
  bool get isDone => cardCount > 0 && _toStudy == 0;

  String get headline {
    if (cardCount == 0) return 'No cards yet';
    if (_toStudy > 0) return '${countLabel(_toStudy, 'card')} to study';
    return activity.reviewsToday > 0
        ? "You're done for today"
        : 'Nothing to study today';
  }

  /// Null when there's nothing to add to [headline].
  String? get detail {
    if (cardCount == 0) return 'Add some to start studying';
    if (_toStudy > 0) {
      return [
        if (dueCount > 0) '$dueCount due',
        if (newCount > 0) '$newCount new',
      ].join(', ');
    }
    final next = forecast.next;
    if (next == null) return null;
    final date = dayLabel(forecast.dateOf(next.day), today: forecast.today);
    final when = switch (next.day) {
      // Learning cards, which come back after minutes.
      0 => 'later today',
      1 => 'tomorrow',
      _ => '${isFarOff(next.day) ? 'in' : 'on'} $date',
    };
    return 'Next: ${countLabel(next.count, 'card')} $when';
  }
}
