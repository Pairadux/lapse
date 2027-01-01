import 'package:lapse/core/theme/app_colors.dart';
import 'package:lapse/core/theme/app_gradients.dart';
import 'package:lapse/core/theme/app_theme.dart';
import 'package:lapse/core/theme/spacing.dart';
import 'package:lapse/core/utils/animation_phase.dart';
import 'package:lapse/core/utils/reduced_motion.dart';
import 'package:lapse/core/utils/wide_window.dart';
import 'package:lapse/core/widgets/echo_stack.dart';
import 'package:lapse/features/study/domain/today.dart';
import 'package:lapse/features/study/presentation/widgets/card_flight.dart';
import 'package:material_ui/material_ui.dart';

/// Today's cards as a stack, with how many there are to study on top, or a
/// check once they're done. The stack is then closed up.
///
/// Its top card can fly into a study session and back: see [TodayStackState].
class TodayStack extends StatefulWidget {
  final Today today;

  const TodayStack(this.today, {super.key});

  @override
  State<TodayStack> createState() => TodayStackState();
}

class TodayStackState extends State<TodayStack>
    with SingleTickerProviderStateMixin {
  /// The card flies back, then those behind it slide out from under it.
  static const _flightTime = Durations.long2;
  static const _slideTime = Durations.medium1;

  late final _return = AnimationController(
    vsync: this,
    duration: _flightTime + _slideTime,
    value: 1,
  );
  late final _flight = _return.phase(length: _flightTime);
  late final _slide = _return.phase(
    start: _flightTime,
    length: _slideTime,
    curve: Curves.easeOutCubic,
  );
  final _flyingCard = OverlayPortalController();
  bool _topCardIsAway = false;
  Offset _flownFrom = Offset.zero;

  Today get _today => widget.today;
  double get _cardWidth => isWideWindow(context) ? 78 : 60;
  Size get _cardSize => EchoStack.cardSizeOf(_cardWidth);

  // A card behind the top one means there's another to study.
  int get _count => _today.isDone ? 4 : _today.toStudy.clamp(1, 5);

  // Once done, the cards are half as far apart, and half as faded.
  double get _step => _today.isDone ? Spacing.xs : Spacing.sm;
  double get _fade =>
      _today.isDone ? (1 + EchoStack.defaultFade) / 2 : EchoStack.defaultFade;

  @override
  void dispose() {
    _return.dispose();
    super.dispose();
  }

  /// Takes the top card off the stack, for it to fly away. Returns null, and
  /// leaves it there, if it isn't in view or the system asks for less movement.
  CardTakeoff? takeOff() {
    if (prefersReducedMotion(context) || !_isTopCardInView) return null;
    if (_flyingCard.isShowing) {
      _return.value = 1;
      _flyingCard.hide();
    }
    setState(() => _topCardIsAway = true);
    return CardTakeoff(
      place: EchoStack.cardAt(_topCardIn(Overlay.of(context).context)),
      content: _buildContent(_cardWidth),
    );
  }

  /// Puts the top card back without a flight.
  void putBack() => setState(() => _topCardIsAway = false);

  /// Has the top card fly back from [center], a point in the overlay that holds
  /// the pages.
  void flyBackFrom(Offset center) {
    putBack();
    if (!_isTopCardInView) return;
    _flownFrom = center;
    _flyingCard.show();
    _return.forward(from: 0).whenComplete(_flyingCard.hide);
  }

  bool get _isTopCardInView {
    final list = Scrollable.maybeOf(context)?.context;
    if (list == null) return true;
    final card = _topCardIn(list);
    return card.top >= 0 && card.bottom <= list.size!.height;
  }

  /// The top card's place within [ancestor].
  Rect _topCardIn(BuildContext ancestor) {
    final stack = context.findRenderObject()! as RenderBox;
    return stack.localToGlobal(
          Offset.zero,
          ancestor: ancestor.findRenderObject(),
        ) &
        _cardSize;
  }

  @override
  Widget build(BuildContext context) {
    final depth = _step * (_count - 1);
    return OverlayPortal.overlayChildLayoutBuilder(
      controller: _flyingCard,
      overlayChildBuilder: _buildFlight,
      child: SizedBox(
        width: _cardSize.width + depth,
        height: _cardSize.height + depth,
        child: AnimatedBuilder(
          animation: _return,
          builder: (context, content) => Visibility.maintain(
            visible: _flight.value == 1,
            child: Align(
              alignment: Alignment.topLeft,
              child: EchoStack(
                cardWidth: _cardWidth,
                count: _count,
                hasTopCard: !_topCardIsAway,
                step: _step * _slide.value,
                fade: _fade,
                fill: AppGradients.card,
                child: content,
              ),
            ),
          ),
          child: _buildContent(_cardWidth),
        ),
      ),
    );
  }

  Widget _buildFlight(BuildContext context, OverlayChildLayoutInfo stack) =>
      CardFlight(
        animation: _flight,
        from: EchoStack.cardAt(
          Rect.fromCenter(
            center: _flownFrom,
            width: _cardSize.width * 2,
            height: _cardSize.height * 2,
          ),
        ),
        to: EchoStack.cardAt(
          MatrixUtils.transformRect(
            stack.childPaintTransform,
            Offset.zero & _cardSize,
          ),
        ),
        front: _buildContent(_cardWidth * 2),
      );

  /// What's on the top card. The check and the number are at most half as large
  /// as the card is wide.
  Widget _buildContent(double cardWidth) {
    if (_today.isDone) {
      return Icon(
        Icons.check,
        size: cardWidth / 2,
        color: AppColors.textOnPrimary,
      );
    }
    return Padding(
      // Long numbers shrink to keep this much room on each side.
      padding: EdgeInsets.symmetric(horizontal: cardWidth * .15),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          '${_today.toStudy}',
          // The card keeps its size, so the number does too.
          textScaler: TextScaler.noScaling,
          style: AppTheme.headline.copyWith(
            fontSize: cardWidth / 2,
            height: 1,
            color: AppColors.textOnPrimary,
          ),
        ),
      ),
    );
  }
}
