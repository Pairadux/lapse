import 'package:lapse/core/theme/app_colors.dart';
import 'package:lapse/core/theme/spacing.dart';
import 'package:material_ui/material_ui.dart';

/// How many cards of a deck to study today: `5 due · 8 new`.
class DueBadge extends StatelessWidget {
  final int dueCount;
  final int newCount;

  const DueBadge({super.key, required this.dueCount, required this.newCount});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: Spacing.md,
        vertical: Spacing.xs,
      ),
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(Spacing.radiusMd),
      ),
      child: Text(
        [
          if (dueCount > 0) '$dueCount due',
          if (newCount > 0) '$newCount new',
        ].join(' · '),
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: AppColors.primary,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
