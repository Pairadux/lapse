import 'dart:math';

import 'package:fl_chart/fl_chart.dart';
import 'package:lapse/core/theme/app_colors.dart';
import 'package:lapse/core/theme/spacing.dart';
import 'package:lapse/core/utils/count_label.dart';
import 'package:lapse/core/utils/day_label.dart';
import 'package:lapse/features/study/domain/due_forecast.dart';
import 'package:material_ui/material_ui.dart';

/// How many cards are due on each of the next days, with a scale.
class DueForecastChart extends StatelessWidget {
  final DueForecast forecast;

  const DueForecastChart({super.key, required this.forecast});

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

  @override
  Widget build(BuildContext context) {
    final days = [for (var day = 0; day <= forecast.lastDay; day++) day];
    final most = days.map(forecast.countOn).reduce(max);
    final step = _scaleStep(most);

    return BarChart(
      BarChartData(
        alignment: BarChartAlignment.spaceAround,
        // The first line above the highest bar.
        maxY: ((most ~/ step + 1) * step).toDouble(),
        barTouchData: _tooltips(
          forecast,
          (day) => day == 0 ? 'Today' : 'Day $day',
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
        barGroups: [for (final day in days) _buildBar(day)],
      ),
    );
  }

  BarChartGroupData _buildBar(int day) {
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

/// The same as [DueForecastChart] at a glance: bars without a scale, for a low
/// and wide space.
class DueForecastBars extends StatelessWidget {
  /// Three weeks at least. Fewer bars would be blocks rather than bars.
  static const _minLastDay = 20;

  final DueForecast forecast;

  const DueForecastBars({super.key, required this.forecast});

  @override
  Widget build(BuildContext context) {
    final lastDay = max(forecast.lastDay, _minLastDay);
    final most = [
      for (var day = 0; day <= lastDay; day++) forecast.countOn(day),
    ].reduce(max);
    // A day without cards still shows, as a line.
    final maxY = max(most, 1).toDouble();
    final line = maxY / 40;

    return Column(
      children: [
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) => BarChart(
              BarChartData(
                alignment: BarChartAlignment.spaceBetween,
                maxY: maxY,
                barTouchData: _tooltips(
                  forecast,
                  (day) =>
                      dayLabel(forecast.dateOf(day), today: forecast.today),
                ),
                titlesData: const FlTitlesData(show: false),
                gridData: const FlGridData(show: false),
                borderData: FlBorderData(show: false),
                barGroups: [
                  for (var day = 0; day <= lastDay; day++)
                    BarChartGroupData(
                      x: day,
                      barRods: [
                        BarChartRodData(
                          toY: max(forecast.countOn(day).toDouble(), line),
                          color: forecast.countOn(day) == 0
                              ? AppColors.surfaceBright
                              : day == 0
                              ? AppColors.secondary
                              : AppColors.primary,
                          width: constraints.maxWidth / (lastDay + 1) * 0.85,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: Spacing.xs),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            for (final day in [0, lastDay ~/ 2, lastDay])
              Flexible(
                child: Text(
                  dayLabel(forecast.dateOf(day), today: forecast.today),
                  style: Theme.of(context).textTheme.labelSmall,
                  maxLines: 1,
                ),
              ),
          ],
        ),
      ],
    );
  }
}

/// Says how many cards the bar under the pointer stands for.
BarTouchData _tooltips(DueForecast forecast, String Function(int day) label) =>
    BarTouchData(
      touchTooltipData: BarTouchTooltipData(
        fitInsideHorizontally: true,
        fitInsideVertically: true,
        getTooltipColor: (_) => AppColors.surfaceElevated,
        getTooltipItem: (group, groupIndex, rod, rodIndex) => BarTooltipItem(
          '${label(group.x)}\n'
          '${countLabel(forecast.countOn(group.x), 'card')}',
          const TextStyle(
            color: AppColors.textPrimary,
            fontSize: 12,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
    );
