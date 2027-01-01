import 'package:flutter/widgets.dart';
import 'package:lapse/core/theme/app_colors.dart';
import 'package:lapse/features/study/domain/rating.dart';

/// How a rating is shown.
extension RatingStyle on Rating {
  String get label => switch (this) {
    Rating.again => 'Again',
    Rating.hard => 'Hard',
    Rating.good => 'Good',
    Rating.easy => 'Easy',
  };

  Color get color => switch (this) {
    Rating.again => AppColors.ratingAgain,
    Rating.hard => AppColors.ratingHard,
    Rating.good => AppColors.ratingGood,
    Rating.easy => AppColors.ratingEasy,
  };
}
