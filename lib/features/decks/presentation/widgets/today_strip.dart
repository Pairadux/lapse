import 'dart:math';

import 'package:lapse/core/theme/app_colors.dart';
import 'package:lapse/core/theme/app_gradients.dart';
import 'package:lapse/core/theme/app_theme.dart';
import 'package:lapse/core/theme/spacing.dart';
import 'package:lapse/core/utils/count_label.dart';
import 'package:lapse/core/utils/wide_window.dart';
import 'package:lapse/core/widgets/echo_stack.dart';
import 'package:lapse/core/widgets/gradient_box.dart';
import 'package:lapse/features/study/domain/today.dart';
import 'package:lapse/features/study/presentation/widgets/due_forecast_chart.dart';
import 'package:material_ui/material_ui.dart';

/// Today at the top of the home screen: what's left to study, how much was
/// studied, and in a wide window what's coming up.
class TodayStrip extends StatelessWidget {
  /// The window widths from which the forecast fits next to the numbers, and
  /// from which everything fits in one row.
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

  /// Looks like part of the top bar, and scrolls away with the decks. Without
  /// the forecast, so the decks stay in view.
  Widget _buildForPhone(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: Spacing.sm),
    padding: const EdgeInsets.fromLTRB(
      Spacing.lg,
      Spacing.md,
      Spacing.lg,
      Spacing.lg,
    ),
    decoration: const BoxDecoration(
      color: AppColors.surface,
      // Fills the gap to the top bar when an iPhone's list is pulled down.
      boxShadow: [BoxShadow(color: AppColors.surface, offset: Offset(0, -200))],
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
              Text(
                today.headline,
                style: textTheme.titleLarge
                    ?.merge(AppTheme.headline)
                    .copyWith(fontSize: isWideWindow(context) ? 23 : 20),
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
    if (!today.isDone) return _StudyButton(onPressed: onStudy);
    if (today.extraNewCards == 0) return null;
    return OutlinedButton(
      onPressed: onStudyExtra,
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.primaryLight,
      ).merge(_pill),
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

/// Today's cards as a stack, with how many there are to study on top, or a
/// check once they're done. The stack is then closed up.
class _TodayStack extends StatelessWidget {
  final Today today;

  const _TodayStack(this.today);

  @override
  Widget build(BuildContext context) {
    final size = isWideWindow(context)
        ? const Size(78, 104)
        : const Size(62, 82);
    if (today.isDone) {
      return EchoStack(
        cardSize: size,
        step: 4,
        echoes: const [.75, .55, .38],
        child: Icon(
          Icons.check,
          size: size.width / 2,
          color: AppColors.textOnPrimary,
        ),
      );
    }

    final count = '${today.toStudy}';
    return EchoStack(
      cardSize: size,
      step: 9,
      // A card behind the top one means there's another to study.
      echoes: const [.5, .3, .18, .1].take(max(0, today.toStudy - 1)).toList(),
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: size.width * .1),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            count,
            // The card keeps its size, so the number does too.
            textScaler: TextScaler.noScaling,
            style: AppTheme.headline.copyWith(
              fontSize: size.width * (count.length < 3 ? .47 : .38),
              height: 1,
              color: AppColors.textOnPrimary,
            ),
          ),
        ),
      ),
    );
  }
}

/// The same size on every platform, though desktop buttons are lower elsewhere.
final _pill = ButtonStyle(
  visualDensity: VisualDensity.standard,
  shape: const WidgetStatePropertyAll(StadiumBorder()),
  minimumSize: const WidgetStatePropertyAll(Size(0, 40)),
  padding: const WidgetStatePropertyAll(
    EdgeInsets.symmetric(horizontal: Spacing.xl, vertical: Spacing.sm),
  ),
);

/// Starts studying, so it's filled with the study gradient.
class _StudyButton extends StatelessWidget {
  final VoidCallback onPressed;

  const _StudyButton({required this.onPressed});

  @override
  Widget build(BuildContext context) => FilledButton.icon(
    onPressed: onPressed,
    clipBehavior: Clip.antiAlias,
    style: FilledButton.styleFrom(
      backgroundColor: Colors.transparent,
      foregroundColor: AppColors.textOnPrimary,
      backgroundBuilder: (_, states, child) => GradientBox(
        gradient: AppGradients.study,
        // The gradient covers what the button itself would show here.
        child: ColoredBox(
          color: Colors.white.withValues(alpha: _highlight(states)),
          child: child,
        ),
      ),
    ).merge(_pill),
    icon: const Icon(Icons.play_arrow, size: 18),
    label: const Text('Study', style: TextStyle(fontWeight: FontWeight.w600)),
  );

  static double _highlight(Set<WidgetState> states) {
    if (states.contains(WidgetState.pressed)) return .16;
    if (states.contains(WidgetState.focused)) return .12;
    return states.contains(WidgetState.hovered) ? .08 : 0;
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
          style:
              (isWideWindow(context)
                      ? textTheme.headlineSmall
                      : textTheme.titleLarge)
                  ?.merge(AppTheme.headline)
                  .copyWith(color: AppColors.primaryLight),
        ),
        Text(label, style: textTheme.bodySmall),
      ],
    );
  }
}
