import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:lapse/core/utils/reduced_motion.dart';

bool get isDesktop =>
    Platform.isLinux || Platform.isWindows || Platform.isMacOS;

/// Returns a platform-appropriate page for GoRouter routes.
///
/// Desktop: 150ms crossfade for a standard desktop feel.
/// Mobile: default MaterialPage (inherits theme transitions).
Page<void> buildPage(GoRouterState state, Widget child) {
  if (isDesktop) {
    return CustomTransitionPage(
      key: state.pageKey,
      child: child,
      transitionDuration: _fadeTime,
      reverseTransitionDuration: _fadeTime,
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        return FadeTransition(
          opacity: CurvedAnimation(parent: animation, curve: Curves.easeOut),
          child: child,
        );
      },
    );
  }
  return MaterialPage(key: state.pageKey, child: child);
}

const _fadeTime = Durations.short3;

/// A page that a card can fly to from the page below, and back. Meanwhile, the
/// pages only fade into each other, so the eye follows the card. Each page
/// draws the flight that lands on it.
///
/// Pop it with the point that a card flies back from. Without one, it leaves as
/// any page from [buildPage] does, or with a fade if the system asks for less
/// movement.
class CardFlightPage extends Page<Offset> {
  /// Whether a card flies to this page.
  final bool hasFlight;
  final Widget child;

  const CardFlightPage({
    super.key,
    required this.hasFlight,
    required this.child,
  });

  @override
  Route<Offset> createRoute(BuildContext context) => _CardFlightRoute(this);
}

class _CardFlightRoute extends PageRoute<Offset>
    with MaterialRouteTransitionMixin<Offset> {
  /// The fade starts once the card has lifted off.
  static const _fadeDelay = Durations.short2;
  static const _slowFadeTime = Durations.medium3;

  bool _hasFlight;

  _CardFlightRoute(CardFlightPage page)
    : _hasFlight = page.hasFlight,
      super(settings: page);

  bool get _fades =>
      _hasFlight || isDesktop || prefersReducedMotion(navigator!.context);

  @override
  bool get maintainState => true;

  @override
  Duration get transitionDuration => _hasFlight
      ? _fadeDelay + _slowFadeTime
      : _fades
      ? _fadeTime
      : super.transitionDuration;

  @override
  Duration get reverseTransitionDuration =>
      _fades ? _fadeTime : super.reverseTransitionDuration;

  // The page below would otherwise slide or shrink, and its card with it.
  @override
  bool canTransitionFrom(TransitionRoute<dynamic> previousRoute) =>
      !_fades && super.canTransitionFrom(previousRoute);

  @override
  bool didPop(Offset? result) {
    _hasFlight = result != null;
    return super.didPop(result);
  }

  @override
  Widget buildContent(BuildContext context) =>
      (settings as CardFlightPage).child;

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (!_fades) {
      return super.buildTransitions(
        context,
        animation,
        secondaryAnimation,
        child,
      );
    }
    final isSlow = _hasFlight && animation.status != AnimationStatus.reverse;
    final curve = isSlow
        ? Interval(
            _fadeDelay.inMilliseconds / transitionDuration.inMilliseconds,
            1,
            curve: Curves.ease,
          )
        : Curves.easeOut;
    return FadeTransition(
      opacity: animation.drive(CurveTween(curve: curve)),
      child: child,
    );
  }
}
