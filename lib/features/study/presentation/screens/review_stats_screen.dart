import 'dart:math';
import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lapse/core/theme/app_colors.dart';
import 'package:lapse/core/utils/study_day.dart';
import 'package:lapse/core/widgets/app_snack_bar.dart';
import 'package:lapse/core/theme/spacing.dart';
import 'package:lapse/core/widgets/app_loading_indicator.dart';
import 'package:lapse/features/cards/data/card_repository_provider.dart';
import 'package:lapse/features/study/domain/due_forecast.dart';
import 'package:lapse/core/utils/count_label.dart';

class ReviewStatsScreen extends ConsumerStatefulWidget {
  const ReviewStatsScreen({super.key});

  @override
  ConsumerState<ReviewStatsScreen> createState() => _ReviewStatsScreenState();
}

class _ReviewStatsScreenState extends ConsumerState<ReviewStatsScreen> {
  CardRepository get _cardRepo => ref.read(cardRepositoryProvider);

  DueForecast _forecast = DueForecast(
    const {},
    today: StudyDay.of(DateTime.now()),
  );
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    try {
      final counts = await _cardRepo.getDueDateCounts();
      if (mounted) {
        setState(() {
          _forecast = DueForecast(counts, today: StudyDay.of(DateTime.now()));
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        AppSnackBar.show(context, 'Failed to load stats: $e');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leading: const BackButton(),
        title: const Text('Review Stats'),
      ),
      body: _isLoading ? const AppLoadingIndicator() : _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_forecast.isEmpty) {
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
          Expanded(child: _buildChart()),
          if (_forecast.laterCount > 0) ...[
            const SizedBox(height: Spacing.sm),
            Text(
              '${countLabel(_forecast.laterCount, 'card')} '
              'due after day ${_forecast.lastDay}',
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: AppColors.textTertiary),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildChart() {
    final days = [for (var day = 0; day <= _forecast.lastDay; day++) day];
    final maxY = days.map(_forecast.countOn).reduce(max).toDouble();

    return BarChart(
      BarChartData(
        alignment: BarChartAlignment.spaceAround,
        maxY: maxY + (maxY * 0.15).ceilToDouble().clamp(1, double.infinity),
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
                final interval = (_forecast.lastDay / 7).ceil();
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
              getTitlesWidget: (value, meta) {
                if (value != value.roundToDouble()) {
                  return const SizedBox.shrink();
                }
                return Text(
                  value.toInt().toString(),
                  style: const TextStyle(
                    color: AppColors.textTertiary,
                    fontSize: 10,
                  ),
                );
              },
            ),
          ),
        ),
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          getDrawingHorizontalLine: (value) =>
              FlLine(color: AppColors.outlineVariant, strokeWidth: 0.5),
        ),
        borderData: FlBorderData(show: false),
        barGroups: days.map(_buildBar).toList(),
      ),
    );
  }

  BarChartGroupData _buildBar(int day) {
    return BarChartGroupData(
      x: day,
      barRods: [
        BarChartRodData(
          toY: _forecast.countOn(day).toDouble(),
          color: day == 0 ? AppColors.ratingAgain : AppColors.primary,
          width: 8,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(2)),
        ),
      ],
    );
  }
}
