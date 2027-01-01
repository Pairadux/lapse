import 'dart:math';

import 'package:lapse/core/theme/app_colors.dart';
import 'package:lapse/core/theme/app_theme.dart';
import 'package:lapse/core/theme/spacing.dart';
import 'package:lapse/core/utils/count_label.dart';
import 'package:lapse/core/utils/wide_window.dart';
import 'package:lapse/core/widgets/balanced_text.dart';
import 'package:lapse/core/widgets/dashed_outline.dart';
import 'package:lapse/core/widgets/echo_stack.dart';
import 'package:lapse/features/study/domain/rating.dart';
import 'package:lapse/features/study/domain/session_recap.dart';
import 'package:lapse/features/study/presentation/rating_style.dart';
import 'package:material_ui/material_ui.dart';

/// The end of a study session: how it went, and a stack for each rating with
/// how often it was given. Made to lie on the study gradient.
class SessionSummary extends StatefulWidget {
  final SessionRecap recap;
  final VoidCallback onDone;

  const SessionSummary({super.key, required this.recap, required this.onDone});

  @override
  State<SessionSummary> createState() => _SessionSummaryState();
}

class _SessionSummaryState extends State<SessionSummary>
    with SingleTickerProviderStateMixin {
  /// The space between two stacks, and under the first row of them on phones.
  static const _gap = Spacing.lg;

  late final _controller = AnimationController(vsync: this);
  bool _reduceMotion = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_controller.isDismissed) return;
    _reduceMotion = MediaQuery.disableAnimationsOf(context);
    _controller
      ..duration = _reduceMotion ? Durations.short3 : Durations.long2
      ..forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final isWide = isWideWindow(context);
    final space = SizedBox(height: isWide ? Spacing.xxxl : Spacing.xxl);
    final recap = widget.recap;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        BalancedText(
          recap.headline,
          style: (isWide ? textTheme.displaySmall : textTheme.headlineMedium)
              ?.merge(AppTheme.headline)
              .copyWith(color: AppColors.textPrimary),
        ),
        if (recap.details.isNotEmpty) ...[
          const SizedBox(height: Spacing.sm),
          // On phones, a line for each.
          for (final text in isWide ? [recap.details.join(' ')] : recap.details)
            BalancedText(text, style: textTheme.bodyLarge),
        ],
        space,
        if (recap.cardCount > 0) ...[
          ..._buildStacks(perRow: isWide ? 4 : 2),
          space,
        ],
        // As wide as two stacks.
        FractionallySizedBox(
          widthFactor: isWide ? .5 : 1,
          child: ElevatedButton(
            onPressed: widget.onDone,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.textPrimary,
              foregroundColor: AppColors.primaryDark,
              minimumSize: const Size.fromHeight(Spacing.buttonHeight),
            ),
            child: const Text(
              'Done',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ),
      ],
    );
  }

  List<Widget> _buildStacks({required int perRow}) {
    const ratings = Rating.values;
    final counts = widget.recap.ratingCounts;
    return [
      for (var start = 0; start < ratings.length; start += perRow) ...[
        if (start > 0) const SizedBox(height: _gap),
        Row(
          children: [
            for (var i = start; i < start + perRow; i++) ...[
              if (i > start) const SizedBox(width: _gap),
              Expanded(
                child: _dropIn(
                  i,
                  _RatingStack(
                    rating: ratings[i],
                    count: counts[ratings[i]]!,
                    largestCount: counts.values.reduce(max),
                  ),
                ),
              ),
            ],
          ],
        ),
      ],
    ];
  }

  /// Lets [stack] drop into place. They start one after the other during the
  /// first half, and each takes the other half.
  Widget _dropIn(int index, Widget stack) {
    if (_reduceMotion) {
      return FadeTransition(opacity: _controller, child: stack);
    }
    final start = index / (Rating.values.length - 1) / 2;
    final progress = _controller.drive(
      CurveTween(
        curve: Interval(start, start + .5, curve: Easing.emphasizedDecelerate),
      ),
    );
    return FadeTransition(
      opacity: progress,
      child: SlideTransition(
        position: progress.drive(
          Tween(begin: const Offset(0, -1), end: Offset.zero),
        ),
        child: stack,
      ),
    );
  }
}

/// How often a rating was given, as a stack in its color. More cards behind the
/// top one mean a larger share of the session.
class _RatingStack extends StatelessWidget {
  static const _maxBehind = 4;
  static const _step = Spacing.sm;

  final Rating rating;
  final int count;

  /// Of the rating given most often.
  final int largestCount;

  const _RatingStack({
    required this.rating,
    required this.count,
    required this.largestCount,
  });

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      const depth = _step * _maxBehind;
      final cardWidth = constraints.maxWidth - depth;
      final size = EchoStack.cardSizeOf(cardWidth, isSideways: true);
      return SizedBox(
        height: size.height + depth,
        child: Align(
          alignment: Alignment.topLeft,
          child: count == 0
              ? DashedOutline(
                  size: size,
                  color: AppColors.textPrimary.withValues(
                    alpha: EchoStack.defaultFade,
                  ),
                  child: _buildLabel(context, cardWidth, AppColors.textPrimary),
                )
              : EchoStack(
                  cardWidth: cardWidth,
                  isSideways: true,
                  count: 1 + _behind,
                  step: _step,
                  fill: LinearGradient(colors: [rating.color, rating.color]),
                  child: _buildLabel(context, cardWidth, AppColors.background),
                ),
        ),
      );
    },
  );

  /// At most [_maxBehind], however often the rating was given, and never more
  /// than there are others.
  int get _behind => min(count - 1, (count / largestCount * _maxBehind).ceil());

  Widget _buildLabel(BuildContext context, double cardWidth, Color color) =>
      MergeSemantics(
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: cardWidth * .15),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  groupDigits(count),
                  // The card keeps its size, so the number does too.
                  textScaler: TextScaler.noScaling,
                  style: AppTheme.headline.copyWith(
                    // "4,000" just fits, and all four are the same size.
                    fontSize: cardWidth / 4,
                    height: 1,
                    color: color,
                  ),
                ),
                Text(
                  rating.label,
                  style: Theme.of(
                    context,
                  ).textTheme.labelLarge?.copyWith(color: color),
                ),
              ],
            ),
          ),
        ),
      );
}
