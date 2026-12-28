import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lapse/core/utils/refresh_on_resume.dart';
import 'package:lapse/core/utils/study_day.dart';
import 'package:lapse/features/cards/data/card_repository_provider.dart';
import 'package:lapse/features/study/domain/due_forecast.dart';

/// What the Stats screen shows. Dropped when the screen closes, so it reloads
/// each time it's opened.
final reviewStatsProvider = FutureProvider.autoDispose<DueForecast>((
  ref,
) async {
  refreshOnResume(ref);
  final counts = await ref.watch(cardRepositoryProvider).getDueDateCounts();
  return DueForecast(counts, today: StudyDay.of(DateTime.now()));
});
