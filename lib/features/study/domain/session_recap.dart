import 'dart:math';

import 'package:lapse/core/utils/count_label.dart';
import 'package:lapse/core/utils/day_label.dart';
import 'package:lapse/core/utils/study_day.dart';
import 'package:lapse/features/study/domain/rating.dart';
import 'package:lapse/features/study/domain/review.dart';

/// What a study session came to, and how its summary puts it.
class SessionRecap {
  /// How often each rating was given.
  final Map<Rating, int> ratingCounts;

  /// In how many days each card that was rated comes back.
  final List<int> _daysAway;
  final DateTime _today;

  /// [reviews] are the session's, in order, and [today] is a study day.
  factory SessionRecap(List<Review> reviews, {required DateTime today}) {
    final counts = {for (final rating in Rating.values) rating: 0};
    final daysAway = <String, int>{};
    for (final review in reviews) {
      counts[review.rating] = counts[review.rating]! + 1;
      // A card's last rating says when it comes back.
      final due = review.reviewedAt.add(Duration(days: review.scheduledDays));
      daysAway[review.cardId] = StudyDay.daysBetween(today, StudyDay.of(due));
    }
    return SessionRecap._(counts, daysAway.values.toList(), today);
  }

  const SessionRecap._(this.ratingCounts, this._daysAway, this._today);

  /// How many different cards were rated.
  int get cardCount => _daysAway.length;

  int get _ratingCount => ratingCounts.values.fold(0, (a, b) => a + b);

  /// How many cards don't come back for more than a week.
  int get _safeCount => _daysAway.where((days) => days > 7).length;

  String get headline {
    if (cardCount == 0) return 'No cards rated';
    if (_safeCount == 0) return 'You went through ${_count(cardCount)}';
    return '${_count(_safeCount)} ${_safeCount == 1 ? 'is' : 'are'} safe for '
        'over a week';
  }

  /// The sentences below [headline].
  List<String> get details =>
      cardCount == 0 ? const [] : [?_ratings, _comingBack];

  /// How many cards were rated how often, leaving out what [headline] says.
  String? get _ratings {
    final headlineHasCards = _safeCount == 0;
    if (_ratingCount == cardCount) {
      return headlineHasCards ? null : 'You went through ${_count(cardCount)}.';
    }
    final cards = switch (cardCount) {
      _ when !headlineHasCards => _count(cardCount),
      1 => 'it',
      _ => 'them',
    };
    return 'You rated $cards ${groupDigits(_ratingCount)} times.';
  }

  /// When the first cards come back.
  String get _comingBack {
    final next = _daysAway.reduce(min);
    final count = _daysAway.where((days) => days == next).length;
    final cards = switch (count) {
      1 when cardCount == 1 => 'It comes',
      2 when cardCount == 2 => 'Both come',
      1 => '1 comes',
      _ when count == cardCount => 'All ${groupDigits(count)} come',
      _ => '${groupDigits(count)} come',
    };
    return '$cards back ${returnLabel(next, today: _today)}.';
  }

  static String _count(int cards) =>
      '${groupDigits(cards)} ${cards == 1 ? 'card' : 'cards'}';
}
