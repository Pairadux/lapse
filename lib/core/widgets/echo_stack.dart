import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// A card with [child] on it, and fainter copies of it behind, like the logo's
/// echoes. Its proportions are those of the app icon.
class EchoStack extends StatelessWidget {
  /// How solid each card is, as a share of the one above it.
  static const defaultFade = .62;

  /// A card's long side and its corner radius, as shares of its short side.
  static const _longShare = 4 / 3;
  static const _radiusShare = .18;

  /// Of one card. The cards behind it make the stack larger.
  final double cardWidth;

  /// Whether the cards lie on their side.
  final bool isSideways;

  /// How many cards there are, with the top one.
  final int count;

  /// How much further right and down each card is than the one above it.
  final double step;

  /// What the cards are filled with.
  final Gradient fill;

  /// How solid the top card is.
  final double opacity;
  final double fade;
  final Widget? child;

  const EchoStack({
    super.key,
    required this.cardWidth,
    this.isSideways = false,
    required this.count,
    required this.step,
    required this.fill,
    this.opacity = 1,
    this.fade = defaultFade,
    this.child,
  });

  /// How wide a card can be for [count] of them to fit a square of [side], with
  /// each [stepShare] of its width further than the one above it.
  static double widthToFit(
    double side, {
    required int count,
    required double stepShare,
  }) => side / (_longShare + stepShare * (count - 1));

  static Size cardSizeOf(double width, {bool isSideways = false}) =>
      Size(width, isSideways ? width / _longShare : width * _longShare);

  static double radiusOf(Size card) => card.shortestSide * _radiusShare;

  @override
  Widget build(BuildContext context) {
    final cardSize = cardSizeOf(cardWidth, isSideways: isSideways);
    final depth = step * (count - 1);
    return CustomPaint(
      painter: _EchoPainter(
        card: RRect.fromRectAndRadius(
          Offset.zero & cardSize,
          Radius.circular(radiusOf(cardSize)),
        ),
        step: step,
        fills: [
          for (var i = 0; i < count; i++) fill.scale(opacity * pow(fade, i)),
        ],
      ),
      child: Padding(
        padding: EdgeInsets.only(right: depth, bottom: depth),
        child: SizedBox.fromSize(
          size: cardSize,
          child: Center(child: child),
        ),
      ),
    );
  }
}

class _EchoPainter extends CustomPainter {
  final RRect card;
  final double step;

  /// Of each card, from the front.
  final List<Gradient> fills;

  const _EchoPainter({
    required this.card,
    required this.step,
    required this.fills,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // Each card replaces what it covers instead of blending with it, so the
    // cards don't show through each other, but what's below the stack does.
    canvas.saveLayer(Offset.zero & size, Paint());
    for (var i = fills.length - 1; i >= 0; i--) {
      final shape = card.shift(Offset(step * i, step * i));
      canvas.drawRRect(
        shape,
        Paint()
          ..blendMode = BlendMode.src
          // Far smaller than the gradients that need a GradientBox.
          ..shader = fills[i].createShader(shape.outerRect),
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_EchoPainter old) =>
      old.card != card || old.step != step || !listEquals(old.fills, fills);
}
