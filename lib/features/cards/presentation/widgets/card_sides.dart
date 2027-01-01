import 'dart:math';

import 'package:lapse/core/theme/spacing.dart';
import 'package:lapse/core/utils/reduced_motion.dart';
import 'package:lapse/features/cards/presentation/widgets/card_side_field.dart';
import 'package:lapse/features/study/presentation/widgets/card_side.dart';
import 'package:material_ui/material_ui.dart';

/// The two sides of a card.
enum CardFace { front, back }

/// Lays out a card's front and back. Next to each other, both have the shape of
/// a card being studied. One above the other, they share the height there is,
/// or one folds to a line.
class CardSides extends StatelessWidget {
  final Widget front;
  final Widget back;
  final bool isSideBySide;

  /// The side that's folded while they're above each other, if any.
  final CardFace? folded;

  /// The least height for a side that isn't folded.
  final double minSideHeight;

  const CardSides({
    super.key,
    required this.front,
    required this.back,
    required this.isSideBySide,
    required this.folded,
    required this.minSideHeight,
  });

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder(
    tween: Tween<double>(
      end: switch (folded) {
        CardFace.front => 0,
        null => .5,
        CardFace.back => 1,
      },
    ),
    duration: prefersReducedMotion(context) ? Duration.zero : Durations.short4,
    curve: Curves.fastOutSlowIn,
    builder: (context, frontShare, _) => CustomMultiChildLayout(
      delegate: isSideBySide
          ? _SideBySide(minSideHeight)
          : _Stacked(
              frontShare,
              minHeight:
                  minSideHeight +
                  _Stacked.gap +
                  (folded == null ? minSideHeight : CardSideField.foldedHeight),
            ),
      children: [
        LayoutId(id: CardFace.front, child: front),
        LayoutId(id: CardFace.back, child: back),
      ],
    ),
  );
}

/// Takes up the height it gets, and asks for [minHeight] when that's open.
abstract class _SidesDelegate extends MultiChildLayoutDelegate {
  final double minHeight;

  _SidesDelegate(this.minHeight);

  double heightFor(BoxConstraints constraints) => constraints.maxHeight;

  @override
  Size getSize(BoxConstraints constraints) => Size(
    constraints.maxWidth,
    constraints.hasBoundedHeight ? heightFor(constraints) : minHeight,
  );

  void place(CardFace face, Rect rect) {
    layoutChild(face, BoxConstraints.tight(rect.size));
    positionChild(face, rect.topLeft);
  }

  @override
  bool shouldRelayout(_SidesDelegate old) => old.minHeight != minHeight;
}

class _SideBySide extends _SidesDelegate {
  static const _gap = Spacing.xl;

  _SideBySide(super.minHeight);

  static double _cardWidth(double width) => (width - _gap) / 2;

  @override
  double heightFor(BoxConstraints constraints) => min(
    constraints.maxHeight,
    _cardWidth(constraints.maxWidth) / CardSide.largestSize.aspectRatio,
  );

  @override
  void performLayout(Size size) {
    final card = Size(_cardWidth(size.width), size.height);
    place(CardFace.front, Offset.zero & card);
    place(CardFace.back, Offset(size.width - card.width, 0) & card);
  }
}

class _Stacked extends _SidesDelegate {
  static const gap = Spacing.md;

  /// How far the front is unfolded and the back folded, from 0 to 1. Halfway,
  /// both are as high.
  final double frontShare;

  _Stacked(this.frontShare, {required double minHeight}) : super(minHeight);

  @override
  void performLayout(Size size) {
    const folded = CardSideField.foldedHeight;
    final shared = max(0.0, size.height - gap - 2 * folded);
    final front = folded + shared * frontShare;
    place(CardFace.front, Rect.fromLTWH(0, 0, size.width, front));
    place(
      CardFace.back,
      Rect.fromLTRB(0, front + gap, size.width, max(front + gap, size.height)),
    );
  }

  @override
  bool shouldRelayout(_SidesDelegate old) =>
      super.shouldRelayout(old) ||
      old is! _Stacked ||
      old.frontShare != frontShare;
}
