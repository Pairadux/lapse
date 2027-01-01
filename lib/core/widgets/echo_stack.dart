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

  /// Whether the top card is there. Its place stays empty while it's away.
  final bool hasTopCard;

  /// How much further right and down each card is than the one above it.
  final double step;

  /// What the cards are filled with.
  final Gradient fill;

  /// How solid the top card is.
  final double opacity;
  final double fade;

  /// How far each card has dropped onto the stack, from 0 to 1, starting with
  /// the top card. Empty once they're all in place.
  final List<Animation<double>> drops;
  final Widget? child;

  const EchoStack({
    super.key,
    required this.cardWidth,
    this.isSideways = false,
    required this.count,
    this.hasTopCard = true,
    required this.step,
    required this.fill,
    this.opacity = 1,
    this.fade = defaultFade,
    this.drops = const [],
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

  /// The shape of a card of the size of [rect], there.
  static RRect cardAt(Rect rect) =>
      RRect.fromRectAndRadius(rect, Radius.circular(radiusOf(rect.size)));

  @override
  Widget build(BuildContext context) {
    assert(drops.isEmpty || drops.length == count);
    final cardSize = cardSizeOf(cardWidth, isSideways: isSideways);
    final depth = step * (count - 1);
    return CustomPaint(
      painter: _EchoPainter(
        card: cardAt(Offset.zero & cardSize),
        step: step,
        fills: [
          for (var i = 0; i < count; i++) fill.scale(opacity * pow(fade, i)),
        ],
        hasTopCard: hasTopCard,
        drops: drops,
      ),
      child: Padding(
        padding: EdgeInsets.only(right: depth, bottom: depth),
        child: SizedBox.fromSize(
          size: cardSize,
          child: !hasTopCard
              ? null
              : Center(
                  child: drops.isEmpty
                      ? child
                      : _dropWithTopCard(cardSize, child),
                ),
        ),
      ),
    );
  }

  Widget _dropWithTopCard(Size card, Widget? child) => AnimatedBuilder(
    animation: drops.first,
    builder: (context, child) => Transform.translate(
      offset: Offset(0, -_dropHeight(card) * (1 - drops.first.value)),
      child: Opacity(opacity: drops.first.value, child: child),
    ),
    child: child,
  );
}

/// How far above its place a card starts to drop: twice its height, so it
/// starts well clear of the stack.
double _dropHeight(Size card) => card.height * 2;

class _EchoPainter extends CustomPainter {
  final RRect card;
  final double step;

  /// Of each card, from the front.
  final List<Gradient> fills;
  final bool hasTopCard;
  final List<Animation<double>> drops;

  _EchoPainter({
    required this.card,
    required this.step,
    required this.fills,
    required this.hasTopCard,
    required this.drops,
  }) : super(repaint: Listenable.merge(drops));

  @override
  void paint(Canvas canvas, Size size) {
    final dropHeight = drops.isEmpty ? 0.0 : _dropHeight(card.outerRect.size);
    canvas.saveLayer(
      Rect.fromLTRB(0, -dropHeight, size.width, size.height),
      Paint(),
    );
    for (var i = fills.length - 1; i >= (hasTopCard ? 0 : 1); i--) {
      final arrived = drops.isEmpty ? 1.0 : drops[i].value;
      final shape = card.shift(
        Offset(step * i, step * i - dropHeight * (1 - arrived)),
      );
      // Each card replaces what it covers instead of blending with it, so the
      // cards don't show through each other, but what's below the stack does.
      // While a card drops, it only does so as far as it has arrived.
      canvas
        ..drawRRect(
          shape,
          Paint()
            ..blendMode = BlendMode.dstOut
            ..color = Color.fromRGBO(0, 0, 0, arrived),
        )
        ..drawRRect(
          shape,
          Paint()
            ..blendMode = BlendMode.plus
            // Far smaller than the gradients that need a GradientBox.
            ..shader = fills[i].scale(arrived).createShader(shape.outerRect),
        );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_EchoPainter old) =>
      old.card != card ||
      old.step != step ||
      old.hasTopCard != hasTopCard ||
      !listEquals(old.fills, fills) ||
      !listEquals(old.drops, drops);
}
