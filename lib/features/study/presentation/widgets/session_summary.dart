import 'dart:math';

import 'package:lapse/core/theme/app_colors.dart';
import 'package:lapse/core/theme/app_theme.dart';
import 'package:lapse/core/theme/spacing.dart';
import 'package:lapse/core/utils/animation_phase.dart';
import 'package:lapse/core/utils/count_label.dart';
import 'package:lapse/core/utils/reduced_motion.dart';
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

  /// For the area with the stacks.
  final Key? stacksKey;

  /// Slides the stacks together until they're gone.
  final Animation<double> departure;
  final VoidCallback onDone;

  const SessionSummary({
    super.key,
    required this.recap,
    this.stacksKey,
    this.departure = kAlwaysDismissedAnimation,
    required this.onDone,
  });

  @override
  State<SessionSummary> createState() => _SessionSummaryState();
}

class _SessionSummaryState extends State<SessionSummary>
    with SingleTickerProviderStateMixin {
  /// The space between two stacks, and under the first row of them on phones.
  static const _gap = Spacing.lg;

  /// The stacks are dealt at an even pace: a card every [_pace], and when a
  /// full stack's last card starts to drop, so does the next stack's first.
  static const _pace = Duration(milliseconds: 25);
  static const _dropTime = Durations.medium2;
  static final _dealTime =
      _pace * (Rating.values.length * _RatingStack.maxBehind) + _dropTime;

  late final _controller = AnimationController(vsync: this);
  bool _reduceMotion = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_controller.isDismissed) return;
    _reduceMotion = prefersReducedMotion(context);
    _controller
      ..duration = _reduceMotion ? Durations.short3 : _dealTime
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
          FadeTransition(
            opacity: _reduceMotion ? _controller : kAlwaysCompleteAnimation,
            child: _buildStacks(perRow: isWide ? 4 : 2),
          ),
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

  /// The stacks at even distances, from which they slide together.
  Widget _buildStacks({required int perRow}) {
    const ratings = Rating.values;
    final counts = widget.recap.ratingCounts;
    final rows = ratings.length ~/ perRow;
    // From -1 at the first of [count] places to 1 at the last.
    double align(int place, int count) =>
        count == 1 ? 0 : 2 * place / (count - 1) - 1;
    final departure = widget.departure.drive(CurveTween(curve: Curves.easeIn));
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = (constraints.maxWidth - _gap * (perRow - 1)) / perRow;
        final height = _RatingStack.heightOf(width);
        return SizedBox(
          key: widget.stacksKey,
          height: height * rows + _gap * (rows - 1),
          child: FadeTransition(
            opacity: ReverseAnimation(departure),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                for (final (i, rating) in ratings.indexed)
                  AlignTransition(
                    alignment: departure.drive(
                      AlignmentTween(
                        begin: Alignment(
                          align(i % perRow, perRow),
                          align(i ~/ perRow, rows),
                        ),
                        end: Alignment.center,
                      ),
                    ),
                    child: ScaleTransition(
                      scale: departure.drive(Tween(begin: 1, end: .5)),
                      child: SizedBox(
                        width: width,
                        height: height,
                        child: _RatingStack(
                          rating: rating,
                          count: counts[rating]!,
                          largestCount: counts.values.reduce(max),
                          dropOf: _reduceMotion
                              ? null
                              : (card) =>
                                    _dropOf(i * _RatingStack.maxBehind + card),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  /// The drop of the card that's dealt after [cardsBefore] others.
  Animation<double> _dropOf(int cardsBefore) => _controller.phase(
    start: _pace * cardsBefore,
    length: _dropTime,
    curve: Curves.easeOutCubic,
  );
}

/// How often a rating was given, as a stack in its color. More cards behind the
/// top one mean a larger share of the session.
class _RatingStack extends StatelessWidget {
  static const maxBehind = 4;
  static const _step = Spacing.sm;

  final Rating rating;
  final int count;

  /// Of the rating given most often.
  final int largestCount;

  /// The drop of each of this stack's cards, by how many of them come before
  /// it: the lowest card is the first. Null if they're in place already.
  final Animation<double> Function(int cardsBefore)? dropOf;

  const _RatingStack({
    required this.rating,
    required this.count,
    required this.largestCount,
    required this.dropOf,
  });

  static const _depth = _step * maxBehind;

  static Size _cardSizeOf(double width) =>
      EchoStack.cardSizeOf(width - _depth, isSideways: true);

  /// Of a stack that's [width] wide.
  static double heightOf(double width) => _cardSizeOf(width).height + _depth;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final card = _cardSizeOf(constraints.maxWidth);
      return Align(
        alignment: Alignment.topLeft,
        child: count == 0
            ? _buildSlot(context, card)
            : _buildStack(context, card.width),
      );
    },
  );

  /// No card drops here, so it only appears when the first one would.
  Widget _buildSlot(BuildContext context, Size size) => FadeTransition(
    opacity: dropOf?.call(0) ?? kAlwaysCompleteAnimation,
    child: DashedOutline(
      size: size,
      color: AppColors.textPrimary.withValues(alpha: EchoStack.defaultFade),
      child: _buildLabel(context, size.width, AppColors.textPrimary),
    ),
  );

  Widget _buildStack(BuildContext context, double cardWidth) => EchoStack(
    cardWidth: cardWidth,
    isSideways: true,
    count: 1 + _behind,
    step: _step,
    fill: LinearGradient(colors: [rating.color, rating.color]),
    drops: [
      if (dropOf case final dropOf?)
        for (var i = _behind; i >= 0; i--) dropOf(i),
    ],
    child: _buildLabel(context, cardWidth, AppColors.background),
  );

  /// At most [maxBehind], however often the rating was given, and never more
  /// than there are others.
  int get _behind => min(count - 1, (count / largestCount * maxBehind).ceil());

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
