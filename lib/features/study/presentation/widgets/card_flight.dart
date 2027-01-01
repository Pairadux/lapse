import 'package:lapse/core/theme/app_gradients.dart';
import 'package:lapse/core/theme/spacing.dart';
import 'package:lapse/core/widgets/gradient_box.dart';
import 'package:lapse/features/study/presentation/widgets/flip_card.dart';
import 'package:material_ui/material_ui.dart';

/// Where a card takes off on its way to the study screen, in the coordinates of
/// the overlay that holds the pages, and what's written on it.
class CardTakeoff {
  final RRect place;
  final Widget content;

  const CardTakeoff({required this.place, required this.content});
}

/// One of today's cards on its way from one place to another. It lifts off,
/// then flies there while it takes on the other place's shape. With a [back],
/// it turns over on the way.
///
/// What's on it is laid out once and then only scaled: fitting a card's text
/// takes several layouts.
///
/// Made to fill an overlay. It's gone once it has landed: show the card itself
/// from then on.
class CardFlight extends StatelessWidget {
  /// How long a flight takes that turns the card over.
  static const turningTime = Durations.long4;

  /// How high a card lifts before it sets off, and for how much of its way.
  static const _lift = Spacing.sm;
  static const _liftShare = .16;

  static const _curve = Curves.fastOutSlowIn;

  /// The turn takes as long as it does when a card is tapped, and is over
  /// before the card comes to rest.
  static final _turn = Interval(
    _shareOf(Durations.short4),
    _shareOf(Durations.short4 + FlipCard.turnTime),
    curve: FlipCard.turnCurve,
  );

  static double _shareOf(Duration time) =>
      time.inMilliseconds / turningTime.inMilliseconds;

  /// From 0 at takeoff to 1 when the card lands, at an even pace.
  final Animation<double> animation;
  final RRect from;
  final RRect to;

  /// What's on the card, for its size at takeoff.
  final Widget front;

  /// The whole card that's up after the turn, for its size when it lands.
  final Widget? back;

  const CardFlight({
    super.key,
    required this.animation,
    required this.from,
    required this.to,
    required this.front,
    this.back,
  });

  /// Where the card is and its shape there, without the turn.
  RRect get _place {
    final progress = _curve.transform(animation.value);
    final lifted = from.shift(const Offset(0, -_lift));
    return progress < _liftShare
        ? RRect.lerp(from, lifted, progress / _liftShare)!
        : RRect.lerp(lifted, to, (progress - _liftShare) / (1 - _liftShare))!;
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: ExcludeSemantics(
      child: AnimatedBuilder(
        animation: animation,
        builder: (context, _) {
          if (animation.value == 1) return const SizedBox.shrink();
          final place = _place;
          final turned = back == null ? 0.0 : _turn.transform(animation.value);
          return Stack(
            children: [
              Positioned.fromRect(
                rect: place.outerRect,
                child: Transform(
                  alignment: Alignment.center,
                  transform: cardTurn(
                    turned,
                    axis: Axis.horizontal,
                    // In proportion, so a wide card doesn't swing out more.
                    distance: place.width * 3,
                  ),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Offstage(
                        offstage: turned >= .5,
                        child: _buildFront(place),
                      ),
                      if (back case final back?)
                        Offstage(
                          offstage: turned < .5,
                          child: _scale(back, to),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    ),
  );

  Widget _buildFront(RRect place) => ClipRRect(
    borderRadius: BorderRadius.all(place.tlRadius),
    child: GradientBox(
      gradient: AppGradients.card,
      child: _scale(Center(child: front), from),
    ),
  );

  /// Lays out [child] for a card of the shape of [original], and scales it to
  /// fit the one it's on now.
  Widget _scale(Widget child, RRect original) => FittedBox(
    child: RepaintBoundary(
      child: SizedBox(
        width: original.width,
        height: original.height,
        child: child,
      ),
    ),
  );
}
