import 'package:lapse/core/theme/app_colors.dart';
import 'package:lapse/core/theme/spacing.dart';
import 'package:lapse/core/utils/count_label.dart';
import 'package:lapse/core/utils/wide_window.dart';
import 'package:lapse/features/study/domain/today.dart';
import 'package:lapse/features/study/presentation/widgets/due_forecast_chart.dart';
import 'package:material_ui/material_ui.dart';

/// Today at the top of the home screen: what's left to study, how much was
/// studied, and in a wide window what's coming up.
class TodayStrip extends StatelessWidget {
  /// The window widths from which the forecast fits next to the numbers, and
  /// from which everything fits in one row.
  static const _forecastWidth = 760.0;
  static const _oneRowWidth = 1200.0;

  final Today today;

  /// Studies what's left today.
  final VoidCallback onStudy;

  /// Studies [Today.extraNewCards] more new cards.
  final VoidCallback onStudyExtra;

  const TodayStrip({
    super.key,
    required this.today,
    required this.onStudy,
    required this.onStudyExtra,
  });

  @override
  Widget build(BuildContext context) {
    if (!isWideWindow(context)) return _buildCard(context);
    return Container(
      color: AppColors.surface,
      padding: const EdgeInsets.fromLTRB(
        Spacing.xl,
        Spacing.md,
        Spacing.xl,
        Spacing.xl,
      ),
      child: isWindowAtLeast(context, _oneRowWidth)
          ? _buildOneRow(context)
          : _buildTwoRows(context),
    );
  }

  Widget _buildOneRow(BuildContext context) {
    const divider = SizedBox(
      height: 88,
      child: VerticalDivider(width: Spacing.xxl * 2),
    );
    return Row(
      children: [
        _buildHeadline(context),
        if (_button case final button?) ...[
          const SizedBox(width: Spacing.xl),
          button,
        ],
        divider,
        ..._buildStats(context),
        if (_hasForecast) ...[divider, Expanded(child: _buildForecast())],
      ],
    );
  }

  Widget _buildTwoRows(BuildContext context) => Column(
    children: [
      Row(
        children: [
          Expanded(child: _buildHeadline(context)),
          if (_button case final button?) Flexible(child: button),
        ],
      ),
      const SizedBox(height: Spacing.lg),
      if (_hasForecast && isWindowAtLeast(context, _forecastWidth))
        Row(
          children: [
            ..._buildStats(context),
            const SizedBox(width: Spacing.lg),
            Expanded(child: _buildForecast()),
          ],
        )
      else
        _buildSpreadStats(context),
    ],
  );

  /// For phones: without the forecast, so the decks stay in view.
  Widget _buildCard(BuildContext context) => Card(
    margin: const EdgeInsets.symmetric(
      horizontal: Spacing.cardMarginH,
      vertical: Spacing.cardMarginV,
    ),
    child: Padding(
      padding: const EdgeInsets.all(Spacing.cardPadding),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: _buildHeadline(context)),
              if (!today.isDone) ?_button,
            ],
          ),
          const SizedBox(height: Spacing.md),
          _buildSpreadStats(context),
          if (today.isDone)
            if (_button case final button?) ...[
              const SizedBox(height: Spacing.md),
              button,
            ],
        ],
      ),
    ),
  );

  Widget _buildHeadline(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final color = today.isDone ? AppColors.success : AppColors.primaryLight;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: Spacing.iconContainerSize,
          height: Spacing.iconContainerSize,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(Spacing.radiusMd),
          ),
          child: Icon(today.isDone ? Icons.check : Icons.style, color: color),
        ),
        const SizedBox(width: Spacing.lg),
        Flexible(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                today.headline,
                style: textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (today.detail case final detail?)
                Text(
                  detail,
                  style: textTheme.bodyMedium?.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  /// Null when there's nothing to study.
  Widget? get _button {
    if (today.cardCount == 0) return null;
    if (!today.isDone) {
      return FilledButton.tonalIcon(
        onPressed: onStudy,
        icon: const Icon(Icons.play_arrow, size: 18),
        label: const Text('Study'),
      );
    }
    if (today.extraNewCards == 0) return null;
    return OutlinedButton(
      onPressed: onStudyExtra,
      child: Text('Study ${countLabel(today.extraNewCards, 'more new card')}'),
    );
  }

  List<(String, String)> _stats(BuildContext context) => [
    ('${today.activity.reviewsToday}', 'Reviews today'),
    (today.activity.streakLabel, 'Streak'),
    (
      '${today.newWaiting}',
      isWideWindow(context) ? 'New cards waiting' : 'New waiting',
    ),
  ];

  /// The numbers over the full width, a third for each.
  Widget _buildSpreadStats(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      for (final (value, label) in _stats(context))
        Expanded(
          child: _Stat(value: value, label: label),
        ),
    ],
  );

  List<Widget> _buildStats(BuildContext context) => [
    for (final (index, (value, label)) in _stats(context).indexed) ...[
      if (index > 0) const SizedBox(width: Spacing.xxl),
      _Stat(value: value, label: label),
    ],
  ];

  bool get _hasForecast => !today.forecast.isEmpty;

  Widget _buildForecast() =>
      SizedBox(height: 96, child: DueForecastBars(forecast: today.forecast));
}

class _Stat extends StatelessWidget {
  final String value;
  final String label;

  const _Stat({required this.value, required this.label});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          value,
          style:
              (isWideWindow(context)
                      ? textTheme.headlineSmall
                      : textTheme.titleLarge)
                  ?.copyWith(
                    color: AppColors.primaryLight,
                    fontWeight: FontWeight.bold,
                  ),
        ),
        Text(label, style: textTheme.bodySmall),
      ],
    );
  }
}
