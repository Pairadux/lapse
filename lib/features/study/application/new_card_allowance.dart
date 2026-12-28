import 'dart:math';

import 'package:lapse/core/utils/study_day.dart';
import 'package:lapse/features/study/data/review_repository.dart';

/// How many new cards can still be started today, out of the daily limit.
///
/// It counts again on every call, so it can't go stale. The count comes from
/// the review history, which syncs, so cards started on another device count.
class NewCardAllowance {
  final ReviewRepository _reviewRepository;
  final Future<int> _perDay;
  final DateTime Function() _now;

  NewCardAllowance({
    required ReviewRepository reviewRepository,
    required Future<int> perDay,
    DateTime Function()? clock,
  }) : _reviewRepository = reviewRepository,
       _perDay = perDay,
       _now = clock ?? DateTime.now;

  Future<int> leftToday() async {
    final perDay = await _perDay;
    final started = await _reviewRepository.countNewCardsStarted(
      since: StudyDay.startOf(_now()),
    );
    return max(0, perDay - started);
  }
}
