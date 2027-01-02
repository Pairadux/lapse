import 'dart:math';

import 'package:lapse/core/widgets/echo_stack.dart';
import 'package:lapse/features/study/domain/rating.dart';
import 'package:lapse/features/study/presentation/rating_style.dart';
import 'package:material_ui/material_ui.dart';

/// The end of the tutorial: the four cards come back from where they were
/// swiped to, land on a stack, and burst out of it in their colors. The page
/// that comes next, [child], opens out of the last one.
class CardBurst extends StatelessWidget {
  /// How long a card takes to come back, and how long after it the next one
  /// follows.
  static const _flightTime = Durations.medium2;
  static const _flightPace = Durations.short2;

  /// The same for growing past the screen. The cards follow each other closely,
  /// so that all their colors show at once, as rings, and none fills the screen.
  static const _growTime = Durations.long4;
  static const _growPace = Durations.short1;

  /// From the lowest card to the top one.
  static const _order = [Rating.good, Rating.again, Rating.easy, Rating.hard];

  static final _gatherTime = _flightTime + _flightPace * (_order.length - 1);

  /// How long it all takes.
  static final length = _gatherTime + _growPace * _order.length + _growTime;

  /// How far along the burst begins, from 0 to 1.
  static final burstStart = _shareOf(_gatherTime);

  /// From 0 to 1, at an even pace over [length].
  final Animation<double> animation;
  final Widget child;

  const CardBurst({super.key, required this.animation, required this.child});

  static double _shareOf(Duration time) =>
      time.inMicroseconds / length.inMicroseconds;

  /// How far the step is that begins at [start] and takes [time].
  double _phase(Duration start, Duration time, Curve curve) => Interval(
    _shareOf(start),
    min(1, _shareOf(start + time)),
    curve: curve,
  ).transform(animation.value);

  double _arrived(int card) =>
      _phase(_flightPace * card, _flightTime, Curves.easeOutCubic);

  /// The page follows the cards as one more.
  double _grown(int card) =>
      _phase(_gatherTime + _growPace * card, _growTime, Curves.easeInOutCubic);

  /// Where [card] lies once it has landed. The stack is in the middle of the
  /// screen and takes up a third of it.
  static Rect _placeOf(int card, Size screen) {
    final size = EchoStack.cardSizeOf(screen.shortestSide / 3);
    final step = size.width / 8;
    final above = _order.length - 1 - min(card, _order.length - 1);
    return Rect.fromCenter(
      center: screen.center(Offset.zero),
      width: size.width,
      height: size.height,
    ).translate(
      step * (above - (_order.length - 1) / 2),
      step * (above - (_order.length - 1) / 2),
    );
  }

  /// The shape of [card] while it grows from its place to beyond the screen's
  /// corners.
  RRect _shapeOf(int card, Size screen) {
    final place = _placeOf(card, screen);
    final size = EchoStack.cardSizeOf(
      max(screen.width, screen.height * place.width / place.height) * 1.3,
    );
    final covering = Rect.fromCenter(
      center: screen.center(Offset.zero),
      width: size.width,
      height: size.height,
    );
    return EchoStack.cardAt(Rect.lerp(place, covering, _grown(card))!);
  }

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      IgnorePointer(child: CustomPaint(painter: _CardsPainter(this))),
      ClipRRect(clipper: _PageClipper(this), child: child),
    ],
  );
}

class _CardsPainter extends CustomPainter {
  /// How far a card tilts on its way, as it does while it's swiped.
  static const _tilt = .15;

  final CardBurst burst;

  _CardsPainter(this.burst) : super(repaint: burst.animation);

  @override
  void paint(Canvas canvas, Size size) {
    if (burst.animation.isCompleted) return;
    for (final (card, rating) in CardBurst._order.indexed) {
      final away = 1 - burst._arrived(card);
      if (away == 1) continue;
      final direction = switch (rating.swipe) {
        AxisDirection.left => const Offset(-1, 0),
        AxisDirection.right => const Offset(1, 0),
        AxisDirection.up => const Offset(0, -1),
        AxisDirection.down => const Offset(0, 1),
      };
      final shape = burst._shapeOf(card, size);
      final center = shape.center;
      // From beyond the edge it left by.
      final offset = direction.scale(size.width, size.height) * away;
      canvas
        ..save()
        ..translate(center.dx + offset.dx, center.dy + offset.dy)
        ..rotate(_tilt * direction.dx * away)
        ..drawRRect(shape.shift(-center), Paint()..color = rating.color)
        ..restore();
    }
  }

  @override
  bool shouldRepaint(_CardsPainter old) =>
      old.burst.animation != burst.animation;
}

/// Shows the page through the last card.
class _PageClipper extends CustomClipper<RRect> {
  final CardBurst burst;

  _PageClipper(this.burst) : super(reclip: burst.animation);

  @override
  RRect getClip(Size size) {
    const page = 4;
    return burst._grown(page) == 0 ? RRect.zero : burst._shapeOf(page, size);
  }

  @override
  bool shouldReclip(_PageClipper old) => old.burst.animation != burst.animation;
}
