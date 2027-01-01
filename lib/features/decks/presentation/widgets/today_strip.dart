import 'package:lapse/core/theme/app_colors.dart';
import 'package:lapse/core/theme/app_gradients.dart';
import 'package:lapse/core/theme/app_theme.dart';
import 'package:lapse/core/theme/spacing.dart';
import 'package:lapse/core/utils/count_label.dart';
import 'package:lapse/core/utils/wide_window.dart';
import 'package:lapse/core/widgets/echo_stack.dart';
import 'package:lapse/features/study/domain/today.dart';
import 'package:lapse/features/study/presentation/widgets/due_forecast_chart.dart';
import 'package:lapse/features/study/presentation/widgets/study_button.dart';
import 'package:material_ui/material_ui.dart';

/// Today at the top of the home screen: what's left to study, how much was
/// studied, and in a wide window what's coming up.
class TodayStrip extends StatelessWidget {
  /// The window widths from which the forecast fits next to the numbers, and
  /// from which everything fits in one row, as in the window the app opens with.
  static const _forecastWidth = 760.0;
  static const _oneRowWidth = 1280.0;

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
    if (!isWideWindow(context)) return _buildForPhone(context);
    return Container(
      color: AppColors.surface,
      padding: const EdgeInsets.fromLTRB(
        Spacing.xl,
        Spacing.lg,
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
          Flexible(child: _buildHeadline(context)),
          if (_button case final button?) ...[
            const SizedBox(width: Spacing.xl),
            button,
          ],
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

  /// Without the forecast, so the decks stay in view, and without a background:
  /// the list it's in makes it look like part of the top bar.
  Widget _buildForPhone(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(
      Spacing.lg,
      Spacing.md,
      Spacing.lg,
      Spacing.lg,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildHeadline(context),
        const SizedBox(height: Spacing.lg),
        _buildSpreadStats(context),
        if (_button case final button?) ...[
          const SizedBox(height: Spacing.lg),
          button,
        ],
      ],
    ),
  );

  Widget _buildHeadline(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        // The words next to it say the same.
        ExcludeSemantics(child: _TodayStack(today)),
        const SizedBox(width: Spacing.lg),
        Flexible(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(today.headline, style: _headlineStyle(context)),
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
    if (!today.isDone) return StudyButton(onPressed: onStudy);
    if (today.extraNewCards == 0) return null;
    return OutlinedButton(
      onPressed: onStudyExtra,
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.primaryLight,
      ).merge(StudyButton.pill),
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

/// Of the headline and the numbers.
TextStyle? _headlineStyle(BuildContext context) {
  final textTheme = Theme.of(context).textTheme;
  return (isWideWindow(context)
          ? textTheme.headlineSmall
          : textTheme.titleLarge)
      ?.merge(AppTheme.headline);
}

/// Today's cards as a stack, with how many there are to study on top, or a
/// check once they're done. The stack is then closed up.
class _TodayStack extends StatelessWidget {
  final Today today;

  const _TodayStack(this.today);

  @override
  Widget build(BuildContext context) {
    final cardWidth = isWideWindow(context) ? 78.0 : 60.0;
    // The check and the number are at most half as large as the card is wide.
    final contentSize = cardWidth / 2;
    if (today.isDone) {
      return EchoStack(
        cardWidth: cardWidth,
        count: 4,
        // Half as far apart as with cards to study, and half as faded.
        step: Spacing.xs,
        fade: (1 + EchoStack.defaultFade) / 2,
        fill: AppGradients.card,
        child: Icon(
          Icons.check,
          size: contentSize,
          color: AppColors.textOnPrimary,
        ),
      );
    }
    return EchoStack(
      cardWidth: cardWidth,
      // A card behind the top one means there's another to study.
      count: today.toStudy.clamp(1, 5),
      step: Spacing.sm,
      fill: AppGradients.card,
      child: Padding(
        // Long numbers shrink to keep this much room on each side.
        padding: EdgeInsets.symmetric(horizontal: cardWidth * .15),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            '${today.toStudy}',
            // The card keeps its size, so the number does too.
            textScaler: TextScaler.noScaling,
            style: AppTheme.headline.copyWith(
              fontSize: contentSize,
              height: 1,
              color: AppColors.textOnPrimary,
            ),
          ),
        ),
      ),
    );
  }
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
          style: _headlineStyle(
            context,
          )?.copyWith(color: AppColors.primaryLight),
        ),
        Text(label, style: textTheme.bodySmall),
      ],
    );
  }
}
