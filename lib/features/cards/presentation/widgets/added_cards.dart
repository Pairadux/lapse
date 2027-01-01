import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:lapse/core/theme/app_colors.dart';
import 'package:lapse/core/theme/spacing.dart';
import 'package:lapse/core/utils/animation_phase.dart';
import 'package:lapse/core/utils/count_label.dart';
import 'package:lapse/core/utils/reduced_motion.dart';
import 'package:lapse/features/decks/presentation/widgets/deck_icon.dart';
import 'package:material_ui/material_ui.dart';

/// Shows how each new card joins the ones added before: [AddedCardSource]
/// shrinks onto the small stack in [AddedCardsCount].
class AddedCards {
  static const _flightTime = Durations.medium2;
  static const _landingTime = Durations.medium2;

  final AnimationController _controller;
  late final _flight = _controller.phase(
    length: _flightTime,
    curve: Curves.easeIn,
  );
  late final _landing = _controller.phase(
    start: _flightTime,
    length: _landingTime,
  );
  final _portal = OverlayPortalController();
  final _sourceKey = GlobalKey();
  final _stackKey = GlobalKey();

  /// What the last card looked like when it was added.
  ui.Image? _picture;

  AddedCards(TickerProvider vsync)
    : _controller = AnimationController(
        vsync: vsync,
        duration: _flightTime + _landingTime,
        value: 1,
      );

  /// Sends off a picture of the source as it looks now, so call this before
  /// clearing it.
  void add(BuildContext context) {
    if (prefersReducedMotion(context)) return;
    _picture?.dispose();
    _picture =
        (_sourceKey.currentContext!.findRenderObject()!
                as RenderRepaintBoundary)
            .toImageSync(pixelRatio: MediaQuery.devicePixelRatioOf(context));
    _portal.show();
    _controller.forward(from: 0).whenComplete(_portal.hide);
  }

  void dispose() {
    _controller.dispose();
    _picture?.dispose();
  }
}

/// Holds [child], which looks like the card that gets added.
class AddedCardSource extends StatelessWidget {
  final AddedCards added;
  final Widget child;

  const AddedCardSource({super.key, required this.added, required this.child});

  @override
  Widget build(BuildContext context) => OverlayPortal.overlayChildLayoutBuilder(
    controller: added._portal,
    overlayChildBuilder: (context, source) => IgnorePointer(
      child: AnimatedBuilder(
        animation: added._flight,
        builder: (context, _) {
          final from = MatrixUtils.transformRect(
            source.childPaintTransform,
            Offset.zero & source.childSize,
          );
          final stack =
              added._stackKey.currentContext?.findRenderObject() as RenderBox?;
          final share = added._flight.value;
          // Nothing to fly to while the count is hidden for lack of room.
          if (stack == null || !stack.hasSize || share == 1) {
            return const SizedBox.shrink();
          }
          final center = stack.localToGlobal(
            stack.size.center(Offset.zero),
            ancestor: Overlay.of(context).context.findRenderObject(),
          );
          return Stack(
            children: [
              Positioned.fromRect(
                rect: Rect.lerp(
                  from,
                  // As high as the stack it lands on.
                  Rect.fromCenter(
                    center: center,
                    width: stack.size.height * from.size.aspectRatio,
                    height: stack.size.height,
                  ),
                  share,
                )!,
                child: RawImage(
                  image: added._picture,
                  fit: BoxFit.fill,
                  opacity: AlwaysStoppedAnimation(1 - share / 2),
                ),
              ),
            ],
          );
        },
      ),
    ),
    child: RepaintBoundary(key: added._sourceKey, child: child),
  );
}

/// How many cards were added, with a small solid stack that they land on.
class AddedCardsCount extends StatelessWidget {
  /// The first card makes the stack appear, and the others make it jump a
  /// little.
  static final _appears = CurveTween(curve: Curves.easeOutBack);
  static final _jumps = TweenSequence([
    for (final (begin, end) in [(1.0, 1.25), (1.25, 1.0)])
      TweenSequenceItem(
        tween: Tween(
          begin: begin,
          end: end,
        ).chain(CurveTween(curve: Curves.easeInOut)),
        weight: 1,
      ),
  ]);

  final AddedCards added;
  final int count;

  const AddedCardsCount({super.key, required this.added, required this.count});

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    spacing: Spacing.sm,
    children: [
      ScaleTransition(
        key: added._stackKey,
        scale: added._landing.drive(count == 1 ? _appears : _jumps),
        child: const DeckIcon(fadedShare: 0, size: Spacing.iconSize),
      ),
      Flexible(
        child: Text(
          '${countLabel(count, 'card')} added',
          style: Theme.of(
            context,
          ).textTheme.bodyMedium?.copyWith(color: AppColors.textSecondary),
        ),
      ),
    ],
  );
}
