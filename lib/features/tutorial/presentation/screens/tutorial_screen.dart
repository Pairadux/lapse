import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lapse/core/routing/page_transitions.dart' show isDesktop;
import 'package:lapse/core/utils/reduced_motion.dart';
import 'package:lapse/features/tutorial/presentation/providers/tutorial_offer_provider.dart';
import 'package:lapse/features/tutorial/presentation/widgets/card_burst.dart';
import 'package:lapse/features/tutorial/presentation/widgets/getting_started.dart';
import 'package:lapse/features/tutorial/presentation/widgets/tutorial_session.dart';
import 'package:material_ui/material_ui.dart';

/// Explains the app with a short study session, then shows how to get cards.
/// Opens by itself on a phone's first launch, and from Settings at any time.
class TutorialScreen extends ConsumerStatefulWidget {
  /// Whether cards are rated by swiping, as on phones. Defaults to what the
  /// platform uses.
  final bool? touchLayout;

  const TutorialScreen({super.key, this.touchLayout});

  @override
  ConsumerState<TutorialScreen> createState() => _TutorialScreenState();
}

class _TutorialScreenState extends ConsumerState<TutorialScreen>
    with SingleTickerProviderStateMixin {
  /// Brings in the page after the session.
  late final _arrival = AnimationController(vsync: this);

  bool _isSessionOver = false;
  bool _bursts = false;

  @override
  void dispose() {
    _arrival.dispose();
    super.dispose();
  }

  /// Ends the session, with the burst of cards for those who went through it.
  Future<void> _finish() async {
    // Skip can be tapped while the last card still flies off.
    if (_isSessionOver) return;
    if (prefersReducedMotion(context)) return _skip();
    _leaveSession(bursts: true);
    await _arrival.animateTo(CardBurst.burstStart);
    if (!mounted) return;
    HapticFeedback.heavyImpact();
    await _arrival.forward();
    if (mounted) setState(() {});
  }

  Future<void> _skip() async {
    if (_isSessionOver) return;
    _leaveSession(bursts: false);
    await _arrival.forward();
    if (mounted) setState(() {});
  }

  void _leaveSession({required bool bursts}) {
    unawaited(ref.read(tutorialOfferProvider.notifier).close());
    _arrival.duration = bursts ? CardBurst.length : Durations.short3;
    setState(() {
      _isSessionOver = true;
      _bursts = bursts;
    });
  }

  @override
  Widget build(BuildContext context) => PopScope(
    // Like the study screen, and for the same reason: on an iPhone, going back
    // from the edge would collide with swiping right.
    canPop: _isSessionOver,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) _skip();
    },
    child: Stack(
      fit: StackFit.expand,
      children: [
        if (!_arrival.isCompleted)
          ExcludeFocus(
            key: const ValueKey('session'),
            excluding: _isSessionOver,
            child: TutorialSession(
              isTouch: widget.touchLayout ?? !isDesktop,
              onDone: _finish,
              onSkip: _skip,
            ),
          ),
        if (_isSessionOver)
          KeyedSubtree(
            key: const ValueKey('page'),
            child: _bursts
                ? CardBurst(animation: _arrival, child: const GettingStarted())
                : FadeTransition(
                    opacity: _arrival,
                    child: const GettingStarted(),
                  ),
          ),
      ],
    ),
  );
}
