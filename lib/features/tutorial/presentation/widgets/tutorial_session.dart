import 'package:flutter/services.dart';
import 'package:lapse/core/theme/app_gradients.dart';
import 'package:lapse/core/theme/spacing.dart';
import 'package:lapse/core/widgets/echo_stack.dart';
import 'package:lapse/core/widgets/gradient_box.dart';
import 'package:lapse/features/study/domain/rating.dart';
import 'package:lapse/features/study/presentation/rating_style.dart';
import 'package:lapse/features/study/presentation/widgets/card_stack.dart';
import 'package:lapse/features/study/presentation/widgets/desktop_study_layout.dart';
import 'package:lapse/features/study/presentation/widgets/flip_card.dart';
import 'package:lapse/features/study/presentation/widgets/rating_buttons.dart';
import 'package:lapse/features/study/presentation/widgets/session_progress_bar.dart';
import 'package:lapse/features/study/presentation/widgets/slide_away.dart';
import 'package:lapse/features/study/presentation/widgets/swipeable_card.dart';
import 'package:lapse/features/tutorial/domain/tutorial_step.dart';
import 'package:lapse/features/tutorial/presentation/widgets/tutorial_side.dart';
import 'package:material_ui/material_ui.dart';

/// A study session whose cards explain the app. Each one leaves with the rating
/// it's about. Nothing is saved.
class TutorialSession extends StatefulWidget {
  /// Whether cards are rated by swiping, as on phones, or with buttons and keys.
  final bool isTouch;

  /// Called once the last card is gone.
  final VoidCallback onDone;
  final VoidCallback onSkip;

  const TutorialSession({
    super.key,
    required this.isTouch,
    required this.onDone,
    required this.onSkip,
  });

  @override
  State<TutorialSession> createState() => _TutorialSessionState();
}

class _TutorialSessionState extends State<TutorialSession>
    with SingleTickerProviderStateMixin {
  static const _steps = TutorialStep.all;

  final _focusNode = FocusNode();

  /// Slides a card away that's rated with a button or key.
  late final AnimationController _dismissController = AnimationController(
    vsync: this,
    duration: Durations.short4,
  )..addListener(() => _dismissProgress.value = _dismissController.value);

  /// How far the rated card has gone, from 0 to 1.
  final _dismissProgress = ValueNotifier<double>(0);

  int _index = 0;
  bool _showsAnswer = false;

  /// Whether the card was turned over. From then on it can be rated.
  bool _answerSeen = false;

  bool get _isOver => _index == _steps.length;
  Rating? get _only => _isOver ? null : _steps[_index].rating;

  @override
  void dispose() {
    _focusNode.dispose();
    _dismissController.dispose();
    _dismissProgress.dispose();
    super.dispose();
  }

  void _flip() {
    if (_isOver || _dismissController.isAnimating) return;
    setState(() {
      _showsAnswer = !_showsAnswer;
      _answerSeen = true;
    });
  }

  Future<void> _rate(Rating rating) async {
    if (_isOver || !_answerSeen || _dismissController.isAnimating) return;
    if (_only != null && _only != rating) return;
    HapticFeedback.mediumImpact();
    await _dismissController.forward(from: 0);
    _goOn();
  }

  void _goOn() {
    if (!mounted) return;
    setState(() {
      _dismissProgress.value = 0;
      _index++;
      _showsAnswer = false;
      _answerSeen = false;
    });
    if (_isOver) widget.onDone();
  }

  KeyEventResult _handleKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    if (event.logicalKey == LogicalKeyboardKey.space) {
      _flip();
      return KeyEventResult.handled;
    }
    for (final rating in Rating.values) {
      if (event.character == '${rating.value}') {
        _rate(rating);
        return KeyEventResult.handled;
      }
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      automaticallyImplyLeading: false,
      titleSpacing: Spacing.lg,
      title: const Text('How Lapse works'),
      actions: [
        TextButton(onPressed: widget.onSkip, child: const Text('Skip')),
      ],
      actionsPadding: const EdgeInsets.only(right: Spacing.sm),
    ),
    body: Column(
      children: [
        SessionProgressBar(
          total: _steps.length,
          seen: _index,
          finished: _index,
        ),
        Expanded(
          child: GradientBox(
            gradient: AppGradients.study,
            child: SafeArea(
              top: false,
              child: Focus(
                focusNode: _focusNode,
                autofocus: true,
                onKeyEvent: _handleKey,
                child: _isOver
                    ? const SizedBox.expand()
                    : widget.isTouch
                    ? Padding(
                        padding: const EdgeInsets.all(Spacing.md),
                        child: _buildStack(),
                      )
                    : DesktopStudyLayout(
                        card: _buildStack(),
                        buttons: _buildButtons(),
                      ),
              ),
            ),
          ),
        ),
      ],
    ),
  );

  Widget _buildButtons() => IgnorePointer(
    ignoring: !_answerSeen,
    child: Opacity(
      opacity: _answerSeen ? 1 : RatingButtons.disabledOpacity,
      child: RatingButtons(onRate: _rate, only: _answerSeen ? _only : null),
    ),
  );

  Widget _buildStack() => ValueListenableBuilder(
    valueListenable: _dismissProgress,
    builder: (context, progress, card) => CardStack(
      remainingCards: _steps.length - _index,
      dismissProgress: progress,
      // A swiped card moves itself.
      topCard: widget.isTouch
          ? card!
          : SlideAway(progress: progress, child: card!),
    ),
    child: _buildCard(_steps[_index]),
  );

  Widget _buildCard(TutorialStep step) {
    final card = FlipCard(
      key: ValueKey(_index),
      isFlipped: _showsAnswer,
      onFlip: _flip,
      front: _buildQuestion(step),
      back: _buildAnswer(step),
    );
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: widget.isTouch
          ? SwipeableCard(
              key: ValueKey(('swipe', _index)),
              enabled: _answerSeen,
              only: step.rating,
              onRate: (_) async {
                _goOn();
                return true;
              },
              onDismissProgress: (progress) =>
                  _dismissProgress.value = progress,
              child: card,
            )
          : card,
    );
  }

  Widget _buildQuestion(TutorialStep step) => TutorialSide(
    isLarge: !widget.isTouch,
    picture: _index == 0
        ? const EchoStack(
            cardWidth: 72,
            count: 4,
            step: Spacing.md,
            fill: AppGradients.brand,
          )
        : null,
    text: step.question,
    hint: widget.isTouch
        ? 'Tap the card to turn it over'
        : 'Click the card or press Space to turn it over',
  );

  Widget _buildAnswer(TutorialStep step) {
    final rating = step.rating;
    return TutorialSide(
      isLarge: !widget.isTouch,
      text: step.answer,
      rating: rating,
      showsArrow: widget.isTouch,
      hint: switch ((rating, widget.isTouch)) {
        (null, true) => 'Swipe any way you like',
        (null, false) => 'Rate it any way you like',
        (final rating?, true) => 'Swipe ${rating.swipe.name}',
        (final rating?, false) => 'Press ${rating.value}, or ${rating.label}',
      },
      hintDetail: switch ((rating, widget.isTouch)) {
        (null, true) => "Right if you knew it, left if you didn't",
        (null, false) => "3 if you knew it, 1 if you didn't",
        (final rating?, true) => '${rating.label}: ${rating.meaning}',
        (final rating?, false) => rating.meaning,
      },
    );
  }
}
