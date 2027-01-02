import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:lapse/core/theme/app_colors.dart';
import 'package:lapse/core/theme/spacing.dart';
import 'package:lapse/features/study/domain/rating.dart';
import 'package:lapse/features/study/presentation/rating_style.dart';

/// Wraps a child widget with pan-gesture swipe-to-rate on touch devices.
///
/// Swipe directions map to FSRS ratings:
///   Right → Good, Left → Again, Up → Easy, Down → Hard ([RatingStyle.swipe]).
///
/// Only active when [enabled] is true (i.e. once the answer has been seen).
///
/// A scroll view inside [child] takes the up and down swipes. Wrap its content
/// in [SwipeFromScrollEdge] to get back the ones it has no use for.
class SwipeableCard extends StatefulWidget {
  final Widget child;
  final bool enabled;

  /// Called once the card has left the screen. Answers whether the rating was
  /// saved; if not, the card slides back to be rated again.
  final Future<bool> Function(Rating) onRate;

  /// The only rating the card can be swiped to, or null for any. It slides back
  /// from the others.
  final Rating? only;
  final ValueChanged<double>? onDismissProgress;

  const SwipeableCard({
    super.key,
    required this.child,
    required this.enabled,
    required this.onRate,
    this.only,
    this.onDismissProgress,
  });

  @override
  State<SwipeableCard> createState() => _SwipeableCardState();
}

class _SwipeableCardState extends State<SwipeableCard>
    with SingleTickerProviderStateMixin {
  Offset _dragOffset = Offset.zero;
  bool _isDragging = false;
  bool _isAnimating = false;

  late final AnimationController _returnController;
  late Animation<Offset> _returnAnimation;

  /// Fraction of screen dimension required to commit a swipe.
  static const _commitThresholdH = 0.25;
  static const _commitThresholdV = 0.20;

  /// Maximum rotation in radians during drag.
  static const _maxRotation = 0.15;

  @override
  void initState() {
    super.initState();
    _returnController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 200),
    );
    _returnController.addListener(() {
      setState(() => _dragOffset = _returnAnimation.value);
      _reportDismissProgress();
    });
    _returnController.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        setState(() => _isAnimating = false);
      }
    });
  }

  @override
  void dispose() {
    _returnController.dispose();
    super.dispose();
  }

  Rating? get _currentRating {
    if (_dragOffset.distance < 20) return null;

    final angle = _dragOffset.direction;
    // direction returns radians: 0=right, π/2=down, ±π=left, -π/2=up
    return RatingStyle.swiped(switch (angle) {
      _ when angle.abs() <= math.pi / 4 => AxisDirection.right,
      _ when angle.abs() >= 3 * math.pi / 4 => AxisDirection.left,
      > 0 => AxisDirection.down,
      _ => AxisDirection.up,
    });
  }

  double get _commitProgress {
    final size = MediaQuery.sizeOf(context);
    final threshold = switch (_currentRating?.swipe) {
      AxisDirection.left ||
      AxisDirection.right => size.width * _commitThresholdH,
      _ => size.height * _commitThresholdV,
    };
    return (_dragOffset.distance / threshold).clamp(0.0, 1.0);
  }

  Color get _ratingColor => _currentRating?.color ?? Colors.transparent;

  String get _ratingLabel => _currentRating?.label ?? '';

  void _reportDismissProgress() {
    widget.onDismissProgress?.call(_commitProgress);
  }

  void _onPanStart(DragStartDetails details) {
    if (!widget.enabled || _isAnimating) return;
    _returnController.stop();
    setState(() => _isDragging = true);
  }

  void _onPanUpdate(DragUpdateDetails details) {
    if (!_isDragging) return;
    setState(() => _dragOffset += details.delta);
    _reportDismissProgress();
  }

  void _onPanEnd(DragEndDetails details) {
    if (!_isDragging) return;
    setState(() => _isDragging = false);

    final rating = _currentRating;
    final isAllowed = widget.only == null || widget.only == rating;
    if (rating != null && isAllowed && _commitProgress >= 1.0) {
      _animateOffScreen(rating);
    } else {
      _animateReturn();
    }
  }

  void _animateReturn() {
    _isAnimating = true;
    _returnAnimation = Tween<Offset>(begin: _dragOffset, end: Offset.zero)
        .animate(
          CurvedAnimation(parent: _returnController, curve: Curves.easeOut),
        );
    _returnController
      ..reset()
      ..forward();
  }

  void _animateOffScreen(Rating rating) {
    HapticFeedback.mediumImpact();
    _isAnimating = true;
    // Fly off in the drag direction, well past the screen edge.
    final direction = _dragOffset / _dragOffset.distance;
    final size = MediaQuery.sizeOf(context);
    final exitDistance = size.longestSide * 1.5;
    final target = direction * exitDistance;

    _returnAnimation = Tween<Offset>(
      begin: _dragOffset,
      end: target,
    ).animate(CurvedAnimation(parent: _returnController, curve: Curves.easeIn));

    _returnController
      ..reset()
      ..forward().then((_) async {
        // Don't reset _dragOffset here — the parent's setState will change
        // _currentIndex, giving this widget a new key. The old state (with
        // the off-screen offset) is disposed; the new one starts at zero.
        final saved = await widget.onRate(rating);
        if (!saved && mounted) _animateReturn();
      });
  }

  @override
  Widget build(BuildContext context) {
    // Subtle rotation proportional to horizontal offset.
    final rotation =
        (_dragOffset.dx / MediaQuery.sizeOf(context).width).clamp(-1.0, 1.0) *
        _maxRotation;

    // Slight scale-up as you drag (card "coming forward" from the stack).
    final scale = 1.0 + (_commitProgress * 0.04);

    return Stack(
      clipBehavior: Clip.none,
      children: [
        // The draggable card.
        Transform(
          alignment: Alignment.center,
          transform: Matrix4.identity()
            ..translateByDouble(_dragOffset.dx, _dragOffset.dy, 0, 1)
            ..rotateZ(rotation)
            ..scaleByDouble(scale, scale, 1, 1),
          child: GestureDetector(
            onPanStart: _onPanStart,
            onPanUpdate: _onPanUpdate,
            onPanEnd: _onPanEnd,
            child: Stack(
              children: [
                widget.child,
                // Rating label overlay — inset by Card's default 4dp margin
                // so the border aligns with the card's visible surface.
                if (_currentRating != null && _commitProgress > 0.1)
                  Positioned(
                    left: 4,
                    right: 4,
                    top: 4,
                    bottom: 4,
                    child: IgnorePointer(
                      child: Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(Spacing.radiusLg),
                          border: Border.all(
                            color: _ratingColor.withValues(
                              alpha: _commitProgress * 0.6,
                            ),
                            width: 3,
                          ),
                        ),
                        alignment: _ratingAlignment,
                        padding: const EdgeInsets.all(20),
                        child: Opacity(
                          opacity: _commitProgress.clamp(0.0, 1.0),
                          child: Transform.rotate(
                            angle: _labelRotation,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.surface.withValues(
                                  alpha: 0.85,
                                ),
                                border: Border.all(
                                  color: _ratingColor,
                                  width: 2,
                                ),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                _ratingLabel.toUpperCase(),
                                style: TextStyle(
                                  color: _ratingColor,
                                  fontSize: 24,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 2,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  /// On the side the card comes from, which stays on the screen longest.
  Alignment get _ratingAlignment => switch (_currentRating?.swipe) {
    AxisDirection.right => Alignment.centerLeft,
    AxisDirection.left => Alignment.centerRight,
    AxisDirection.up => Alignment.bottomCenter,
    AxisDirection.down => Alignment.topCenter,
    null => Alignment.center,
  };

  double get _labelRotation => switch (_currentRating?.swipe) {
    AxisDirection.right => -0.2,
    AxisDirection.left => 0.2,
    _ => 0.0,
  };
}

/// Lets a card that scrolls still be rated Easy and Hard by swiping.
///
/// Wraps the content of a scroll view inside a [SwipeableCard]. A drag that
/// starts where nothing is left to scroll in its direction (up at the end, down
/// at the top) moves the card instead. Any other vertical drag only scrolls,
/// even once it reaches the edge, so scrolling never rates a card by accident.
///
/// Does nothing without a [SwipeableCard] above it, as on desktop.
class SwipeFromScrollEdge extends StatelessWidget {
  final Widget child;

  const SwipeFromScrollEdge({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final card = context.findAncestorStateOfType<_SwipeableCardState>();
    if (card == null) return child;

    final position = Scrollable.of(context).position;
    final gestureSettings = MediaQuery.maybeGestureSettingsOf(context);
    return RawGestureDetector(
      gestures: {
        _ScrollEdgeSwipeRecognizer:
            GestureRecognizerFactoryWithHandlers<_ScrollEdgeSwipeRecognizer>(
              _ScrollEdgeSwipeRecognizer.new,
              (recognizer) => recognizer
                ..position = position
                ..isEnabled = (() => card.widget.enabled)
                ..gestureSettings = gestureSettings
                ..onStart = card._onPanStart
                ..onUpdate = card._onPanUpdate
                ..onEnd = card._onPanEnd,
            ),
      },
      child: child,
    );
  }
}

/// Claims drags that start at an edge of [position] and point outwards.
///
/// It sits inside the scroll view, so it sees each move first and wins over the
/// scroll view's own recognizer, which waits for the same distance.
class _ScrollEdgeSwipeRecognizer extends PanGestureRecognizer {
  /// A scroll can come to rest a fraction of a pixel short of the edge.
  static const _edgeTolerance = 1.0;

  late ScrollPosition position;
  late ValueGetter<bool> isEnabled;

  bool _startedAtTop = false;
  bool _startedAtEnd = false;
  double _movedDown = 0;

  @override
  bool isPointerAllowed(PointerEvent event) =>
      isEnabled() &&
      position.maxScrollExtent > position.minScrollExtent &&
      super.isPointerAllowed(event);

  @override
  void addAllowedPointer(PointerDownEvent event) {
    _startedAtTop = position.extentBefore < _edgeTolerance;
    _startedAtEnd = position.extentAfter < _edgeTolerance;
    super.addAllowedPointer(event);
  }

  @override
  void handleEvent(PointerEvent event) {
    if (event is PointerMoveEvent) _movedDown += event.delta.dy;
    super.handleEvent(event);
  }

  @override
  void didStopTrackingLastPointer(int pointer) {
    _movedDown = 0;
    super.didStopTrackingLastPointer(pointer);
  }

  @override
  bool hasSufficientGlobalDistanceToAccept(
    PointerDeviceKind pointerDeviceKind,
    double? deviceTouchSlop,
  ) {
    final slop = computeHitSlop(pointerDeviceKind, gestureSettings);
    return (_startedAtTop && _movedDown > slop) ||
        (_startedAtEnd && _movedDown < -slop);
  }
}
