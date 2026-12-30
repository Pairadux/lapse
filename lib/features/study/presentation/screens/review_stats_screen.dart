import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lapse/core/theme/app_colors.dart';
import 'package:lapse/core/theme/spacing.dart';
import 'package:lapse/core/widgets/app_loading_indicator.dart';
import 'package:lapse/features/study/domain/study_activity.dart';
import 'package:lapse/features/study/presentation/providers/review_stats_provider.dart';
import 'package:lapse/features/study/presentation/widgets/due_forecast_chart.dart';
import 'package:lapse/core/utils/count_label.dart';

class ReviewStatsScreen extends ConsumerWidget {
  const ReviewStatsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leading: const BackButton(),
        title: const Text('Review Stats'),
      ),
      body: ref
          .watch(reviewStatsProvider)
          .when(
            loading: () => const AppLoadingIndicator(),
            error: (e, _) => Center(child: Text('Failed to load stats: $e')),
            data: (stats) =>
                SafeArea(top: false, child: _buildBody(context, stats)),
          ),
    );
  }

  Widget _buildBody(BuildContext context, ReviewStats stats) {
    final (:activity, :forecast) = stats;
    if (activity.isEmpty && forecast.isEmpty) {
      return const Center(
        child: Text(
          'No reviews yet — study some cards first.',
          style: TextStyle(color: AppColors.textTertiary),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.all(Spacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildActivity(activity),
          if (!forecast.isEmpty) ...[
            const SizedBox(height: Spacing.xl),
            Text(
              'Due Date Forecast',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: Spacing.xs),
            Text(
              'Cards due per day from today',
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: AppColors.textTertiary),
            ),
            const SizedBox(height: Spacing.lg),
            Expanded(child: DueForecastChart(forecast: forecast)),
            if (forecast.laterCount > 0) ...[
              const SizedBox(height: Spacing.sm),
              Text(
                '${countLabel(forecast.laterCount, 'card')} '
                'due after day ${forecast.lastDay}',
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(color: AppColors.textTertiary),
              ),
            ],
          ],
        ],
      ),
    );
  }

  Widget _buildActivity(StudyActivity activity) {
    return Row(
      children: [
        Expanded(
          child: _StatTile(
            label: 'Reviews today',
            value: '${activity.reviewsToday}',
          ),
        ),
        const SizedBox(width: Spacing.md),
        Expanded(
          child: _StatTile(label: 'Streak', value: activity.streakLabel),
        ),
      ],
    );
  }
}

class _StatTile extends StatelessWidget {
  final String label;
  final String value;

  const _StatTile({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(Spacing.cardPadding),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              value,
              style: textTheme.headlineSmall?.copyWith(
                color: AppColors.primaryLight,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: Spacing.xs),
            Text(
              label,
              style: textTheme.bodySmall?.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
