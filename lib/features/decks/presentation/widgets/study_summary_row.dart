import 'package:lapse/core/theme/app_colors.dart';
import 'package:lapse/core/theme/spacing.dart';
import 'package:lapse/core/utils/count_label.dart';
import 'package:material_ui/material_ui.dart';

/// How many cards there are and how many to study today, with a Study button.
class StudySummaryRow extends StatelessWidget {
  final int cardCount;
  final int dueCount;
  final int newCount;

  /// Null disables the button.
  final VoidCallback? onStudy;

  const StudySummaryRow({
    super.key,
    required this.cardCount,
    required this.dueCount,
    required this.newCount,
    required this.onStudy,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: Spacing.lg,
        vertical: Spacing.sm,
      ),
      child: Row(
        children: [
          Expanded(
            child: Text.rich(
              TextSpan(
                text: countLabel(cardCount, 'card'),
                children: [
                  for (final count in [
                    '$dueCount due',
                    if (newCount > 0) '$newCount new',
                  ]) ...[
                    const TextSpan(
                      text: '  ·  ',
                      style: TextStyle(color: AppColors.textTertiary),
                    ),
                    TextSpan(
                      text: count,
                      style: const TextStyle(
                        color: AppColors.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ],
              ),
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ),
          const SizedBox(width: Spacing.sm),
          FilledButton.tonalIcon(
            onPressed: onStudy,
            icon: const Icon(Icons.play_arrow, size: 18),
            label: const Text('Study'),
          ),
        ],
      ),
    );
  }
}
