import 'package:lapse/core/theme/app_colors.dart';
import 'package:lapse/features/study/domain/rating.dart';
import 'package:material_ui/material_ui.dart';

/// How a rating is shown, and given by swiping.
extension RatingStyle on Rating {
  String get label => switch (this) {
    Rating.again => 'Again',
    Rating.hard => 'Hard',
    Rating.good => 'Good',
    Rating.easy => 'Easy',
  };

  /// What it says about the card.
  String get meaning => switch (this) {
    Rating.again => 'I forgot it',
    Rating.hard => 'I barely knew it',
    Rating.good => 'I knew it',
    Rating.easy => 'I knew it at once',
  };

  Color get color => switch (this) {
    Rating.again => AppColors.ratingAgain,
    Rating.hard => AppColors.ratingHard,
    Rating.good => AppColors.ratingGood,
    Rating.easy => AppColors.ratingEasy,
  };

  /// Where a card is swiped to on phones. Sideways says whether it was
  /// remembered, and up or down that it was easier or harder than usual.
  AxisDirection get swipe => switch (this) {
    Rating.again => AxisDirection.left,
    Rating.hard => AxisDirection.down,
    Rating.good => AxisDirection.right,
    Rating.easy => AxisDirection.up,
  };

  IconData get swipeIcon => switch (swipe) {
    AxisDirection.left => Icons.arrow_back,
    AxisDirection.down => Icons.arrow_downward,
    AxisDirection.right => Icons.arrow_forward,
    AxisDirection.up => Icons.arrow_upward,
  };

  /// The rating a swipe towards [direction] gives.
  static Rating swiped(AxisDirection direction) =>
      Rating.values.firstWhere((rating) => rating.swipe == direction);
}
