import 'package:lapse/features/study/domain/rating.dart';

/// One card of the tutorial. Its question and answer explain the app, and the
/// rating it asks for is the one it's about.
class TutorialStep {
  final String question;
  final String answer;

  /// Null if any rating will do.
  final Rating? rating;

  const TutorialStep({
    required this.question,
    required this.answer,
    required this.rating,
  });

  static const _forgotQuestion = 'What if I forgot one?';

  /// Like a real session: the card rated Again comes back at the end.
  static const all = [
    TutorialStep(
      question: 'Welcome to Lapse',
      answer:
          'Memories fade. Lapse shows you each card again around the time '
          "you'd forget it.",
      rating: Rating.good,
    ),
    TutorialStep(
      question: _forgotQuestion,
      answer: 'It comes back in a moment, until you know it.',
      rating: Rating.again,
    ),
    TutorialStep(
      question: 'What if it was easy?',
      answer: "Then you won't see it for a good while.",
      rating: Rating.easy,
    ),
    TutorialStep(
      question: 'And if I barely knew it?',
      answer: 'It counts as known, but comes back sooner.',
      rating: Rating.hard,
    ),
    TutorialStep(
      question: _forgotQuestion,
      answer: 'It comes back, like this one just did.',
      rating: null,
    ),
  ];
}
