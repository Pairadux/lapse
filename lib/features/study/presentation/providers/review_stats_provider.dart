import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lapse/core/utils/refresh_on_resume.dart';
import 'package:lapse/core/utils/study_day.dart';
import 'package:lapse/features/cards/data/card_repository_provider.dart';
import 'package:lapse/features/study/data/review_repository_provider.dart';
import 'package:lapse/features/study/domain/due_forecast.dart';
import 'package:lapse/features/study/domain/study_activity.dart';

typedef ReviewStats = ({StudyActivity activity, DueForecast forecast});

/// What the Stats screen shows. Dropped when the screen closes, so it reloads
/// each time it's opened.
final reviewStatsProvider = FutureProvider.autoDispose<ReviewStats>((
  ref,
) async {
  refreshOnResume(ref);
  return loadReviewStats(
    ref.watch(reviewRepositoryProvider),
    ref.watch(cardRepositoryProvider),
  );
});

Future<ReviewStats> loadReviewStats(
  ReviewRepository reviews,
  CardRepository cards,
) async {
  final (reviewsByDay, dueByDay) = await (
    reviews.countByStudyDay(),
    cards.getDueDateCounts(),
  ).wait;
  final today = StudyDay.of(DateTime.now());
  return (
    activity: StudyActivity(
      reviewsByDay,
      today: today,
      historyLimit: ReviewRepository.keepNewest,
    ),
    forecast: DueForecast(dueByDay, today: today),
  );
}
