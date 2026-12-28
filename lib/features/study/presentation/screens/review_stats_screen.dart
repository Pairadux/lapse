import 'dart:math';
import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lapse/core/theme/app_colors.dart';
import 'package:lapse/core/theme/spacing.dart';
import 'package:lapse/core/widgets/app_loading_indicator.dart';
import 'package:lapse/features/study/domain/due_forecast.dart';
import 'package:lapse/features/study/domain/study_activity.dart';
import 'package:lapse/features/study/presentation/providers/review_stats_provider.dart';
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
            data: (stats) => _buildBody(context, stats),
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
            Expanded(child: _buildChart(forecast)),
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
    final streak = activity.streak;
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
          child: _StatTile(
            label: 'Streak',
            value: activity.streakIsCut
                ? '$streak+ days'
                : countLabel(streak, 'day'),
          ),
        ),
      ],
    );
  }

  /// The step between the lines of a scale up to [most] cards: the smallest of
  /// 1, 2, 5, 10, 20, 50 and so on that keeps them to a handful.
  static int _scaleStep(int most) {
    var power = 1;
    while (true) {
      for (final step in [power, 2 * power, 5 * power]) {
        if (most <= 5 * step) return step;
      }
      power *= 10;
    }
  }

  Widget _buildChart(DueForecast forecast) {
    final days = [for (var day = 0; day <= forecast.lastDay; day++) day];
    final most = days.map(forecast.countOn).reduce(max);
    final step = _scaleStep(most);

    return BarChart(
      BarChartData(
        alignment: BarChartAlignment.spaceAround,
        // The first line above the highest bar.
        maxY: ((most ~/ step + 1) * step).toDouble(),
        barTouchData: BarTouchData(
          touchTooltipData: BarTouchTooltipData(
            getTooltipColor: (_) => AppColors.surfaceElevated,
            getTooltipItem: (group, groupIndex, rod, rodIndex) {
              final day = group.x;
              final count = rod.toY.toInt();
              final label = day == 0 ? 'Today' : 'Day $day';
              return BarTooltipItem(
                '$label\n${countLabel(count, 'card')}',
                const TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              );
            },
          ),
        ),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          rightTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 28,
              getTitlesWidget: (value, meta) {
                final day = value.toInt();
                // Show label for day 0, then every few days to avoid crowding
                final interval = (forecast.lastDay / 7).ceil();
                if (day != 0 && day % interval != 0) {
                  return const SizedBox.shrink();
                }
                return Padding(
                  padding: const EdgeInsets.only(top: Spacing.xs),
                  child: Text(
                    day == 0 ? 'Today' : 'd$day',
                    style: const TextStyle(
                      color: AppColors.textTertiary,
                      fontSize: 10,
                    ),
                  ),
                );
              },
            ),
          ),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 32,
              interval: step.toDouble(),
              getTitlesWidget: (value, meta) => Text(
                value.toInt().toString(),
                style: const TextStyle(
                  color: AppColors.textTertiary,
                  fontSize: 10,
                ),
              ),
            ),
          ),
        ),
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          horizontalInterval: step.toDouble(),
          getDrawingHorizontalLine: (value) =>
              FlLine(color: AppColors.outlineVariant, strokeWidth: 0.5),
        ),
        borderData: FlBorderData(show: false),
        barGroups: [for (final day in days) _buildBar(forecast, day)],
      ),
    );
  }

  BarChartGroupData _buildBar(DueForecast forecast, int day) {
    return BarChartGroupData(
      x: day,
      barRods: [
        BarChartRodData(
          toY: forecast.countOn(day).toDouble(),
          color: day == 0 ? AppColors.ratingAgain : AppColors.primary,
          width: 8,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(2)),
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
