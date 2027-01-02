import 'package:lapse/core/theme/app_colors.dart';
import 'package:lapse/core/theme/spacing.dart';
import 'package:lapse/features/study/domain/rating.dart';
import 'package:lapse/features/study/presentation/rating_style.dart';
import 'package:material_ui/material_ui.dart';

/// The four ratings next to each other, each with the key that does the same.
/// For desktop only: phones rate by swiping.
class RatingButtons extends StatelessWidget {
  /// How solid a button is while it can't be used.
  static const disabledOpacity = .3;

  final ValueChanged<Rating> onRate;

  /// The only button that can be used, or null for all of them.
  final Rating? only;

  const RatingButtons({super.key, required this.onRate, this.only});

  @override
  Widget build(BuildContext context) => Row(
    children: [
      for (final rating in Rating.values) ...[
        if (rating != Rating.values.first) const SizedBox(width: Spacing.sm),
        Expanded(child: _buildButton(context, rating)),
      ],
    ],
  );

  Widget _buildButton(BuildContext context, Rating rating) {
    final isOff = only != null && only != rating;
    return IgnorePointer(
      ignoring: isOff,
      child: Opacity(
        opacity: isOff ? disabledOpacity : 1,
        child: SizedBox(
          height: 56,
          child: ElevatedButton(
            onPressed: () => onRate(rating),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.surface,
              foregroundColor: rating.color,
              padding: EdgeInsets.zero,
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                children: [
                  Text(rating.label),
                  const SizedBox(width: Spacing.sm),
                  Text(
                    '${rating.value}',
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: AppColors.textTertiary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
