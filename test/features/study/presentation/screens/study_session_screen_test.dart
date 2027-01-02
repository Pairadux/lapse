import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:lapse/core/routing/routes.dart';
import 'package:lapse/core/sync/sync_service.dart';
import 'package:lapse/core/theme/spacing.dart';
import 'package:lapse/core/widgets/gradient_box.dart';
import 'package:lapse/features/cards/data/card_repository_provider.dart';
import 'package:lapse/features/cards/domain/flashcard.dart';
import 'package:lapse/features/cards/presentation/screens/card_form_screen.dart';
import 'package:lapse/features/notifications/application/due_reminder_scheduler.dart';
import 'package:lapse/features/notifications/presentation/providers/notification_providers.dart';
import 'package:lapse/features/study/data/review_repository_provider.dart';
import 'package:lapse/features/study/domain/rating.dart';
import 'package:lapse/features/study/domain/review.dart';
import 'package:lapse/features/study/presentation/rating_style.dart';
import 'package:lapse/features/study/presentation/screens/study_session_screen.dart';
import 'package:lapse/features/study/presentation/widgets/card_side.dart';
import 'package:lapse/features/study/presentation/widgets/session_progress_bar.dart';
import 'package:lapse/features/study/presentation/widgets/session_summary.dart';
import 'package:lapse/features/study/presentation/widgets/swipe_help.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../support/phone_view.dart';

class _FakeCardRepository extends CardRepository {
  _FakeCardRepository(this._dueCards);

  final List<Flashcard> _dueCards;
  final List<Flashcard> updated = [];
  int? newCardsAsked;
  bool failsToLoad = false;
  bool failsToSave = false;

  @override
  Future<List<Flashcard>> getDueCards(
    List<String> deckIds, {
    required int newCards,
    DateTime? asOf,
  }) async {
    newCardsAsked = newCards;
    if (failsToLoad) throw StateError('disk error');
    return _dueCards;
  }

  @override
  Future<void> updateSchedule(Flashcard card) async {
    if (failsToSave) throw StateError('disk full');
    updated.add(card);
  }

  // What the card editor uses.
  late final Map<String, Flashcard> _stored = {
    for (final card in _dueCards) card.cardId: card,
  };

  @override
  Future<Flashcard?> getById(String cardId) async => _stored[cardId];

  @override
  Future<bool> updateText(
    String cardId, {
    required String front,
    required String back,
    required List<String> tags,
  }) async {
    _stored[cardId] = _stored[cardId]!.copyWith(
      front: front,
      back: back,
      tags: tags,
    );
    return true;
  }

  @override
  Future<void> delete(String cardId) async => _stored.remove(cardId);

  @override
  Future<bool> frontExistsInDeck({
    required String front,
    required String deckId,
    String? excludeCardId,
  }) async => false;

  @override
  Future<List<String>> getAllTags() async => [];
}

class _FakeReviewRepository extends ReviewRepository {
  final List<Review> added = [];

  @override
  Future<int> countNewCardsStarted({required DateTime since}) async => 5;

  @override
  Future<void> addReview(Review review) async => added.add(review);

  @override
  Future<void> delete(String reviewId) async =>
      added.removeWhere((r) => r.reviewId == reviewId);
}

class _FakeSyncServiceNotifier extends SyncServiceNotifier {
  int pushes = 0;

  /// The review held back by each [pushNow] call.
  final List<String?> uploads = [];

  @override
  SyncState build() => const SyncState();

  @override
  void schedulePush() => pushes++;

  @override
  Future<void> pushNow({String? holdReviewId}) async =>
      uploads.add(holdReviewId);
}

class _FakeReminderScheduler implements DueReminderScheduler {
  int calls = 0;

  @override
  Future<void> rescheduleAll() async => calls++;
}

class _Harness {
  _Harness(this.cardRepo, this.reviewRepo, this.router, this.container);

  final _FakeCardRepository cardRepo;
  final _FakeReviewRepository reviewRepo;
  final GoRouter router;
  final ProviderContainer container;

  bool get syncPaused => container.read(syncServiceProvider).isPaused;
  _FakeSyncServiceNotifier get _sync =>
      container.read(syncServiceProvider.notifier) as _FakeSyncServiceNotifier;
  int get pushes => _sync.pushes;
  List<String?> get uploads => _sync.uploads;
}

/// Pumps a home screen, then pushes the study screen with [cards] due.
///
/// The test host is a desktop platform, so [touchLayout] asks for the phone's.
Future<_Harness> _openStudy(
  WidgetTester tester,
  List<Flashcard> cards, {
  bool touchLayout = false,
  int? newCards,
  bool failsToLoad = false,
  bool hideFurigana = false,
}) async {
  SharedPreferences.setMockInitialValues({'cards.hide_furigana': hideFurigana});
  final cardRepo = _FakeCardRepository(cards)..failsToLoad = failsToLoad;
  final reviewRepo = _FakeReviewRepository();
  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (context, state) => const Scaffold(body: Text('Home')),
      ),
      GoRoute(
        path: '/study',
        builder: (context, state) => StudySessionScreen(
          deckName: 'Deck',
          deckIds: const ['d1'],
          newCards: newCards,
          touchLayout: touchLayout,
        ),
      ),
      GoRoute(
        path: Routes.card,
        builder: (context, state) => CardFormScreen(
          deckId: state.pathParameters['deckId']!,
          card: state.extra! as Flashcard,
          confirmSave: !state.uri.queryParameters.containsKey(
            Routes.studyingParam,
          ),
        ),
      ),
    ],
  );
  final container = ProviderContainer(
    overrides: [
      cardRepositoryProvider.overrideWith((ref) => cardRepo),
      reviewRepositoryProvider.overrideWith((ref) => reviewRepo),
      syncServiceProvider.overrideWith(_FakeSyncServiceNotifier.new),
      dueReminderSchedulerProvider.overrideWith(
        (ref) => _FakeReminderScheduler(),
      ),
    ],
  );
  addTearDown(container.dispose);

  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(routerConfig: router),
    ),
  );
  router.push('/study');
  await tester.pumpAndSettle();
  return _Harness(cardRepo, reviewRepo, router, container);
}

/// Flips the current card and rates it with a desktop keyboard shortcut
/// (the test host is a desktop platform).
Future<void> _flipAndRate(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyEvent(LogicalKeyboardKey.space);
  await tester.pumpAndSettle();
  await tester.sendKeyEvent(key);
  await tester.pumpAndSettle();
}

/// Sends the app to the background and brings it back.
Future<void> _leaveAndReturn(WidgetTester tester) async {
  for (final state in [
    AppLifecycleState.inactive,
    AppLifecycleState.hidden,
    AppLifecycleState.inactive,
    AppLifecycleState.resumed,
  ]) {
    tester.binding.handleAppLifecycleStateChanged(state);
  }
  await tester.pumpAndSettle();
}

Flashcard _newCard(String front, {String back = 'answer'}) =>
    Flashcard.newCard(deckId: 'd1', front: front, back: back);

const _portrait = Size(390, 844);
const _landscape = Size(844, 390);

/// Opens the study screen as on a phone of [size], with a card whose answer is
/// [back] flipped over, and one more card behind it.
Future<_Harness> _openAnswerOnPhone(
  WidgetTester tester,
  String back, {
  Size size = _portrait,
}) async {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final h = await _openStudy(tester, [
    _newCard('one', back: back),
    _newCard('two'),
  ], touchLayout: true);
  await tester.tap(find.text('one', findRichText: true));
  await tester.pumpAndSettle();
  return h;
}

/// The scroll position of the card side on screen.
ScrollPosition _cardScroll(WidgetTester tester) => tester
    .state<ScrollableState>(
      find.descendant(
        of: find.byType(CardSide),
        matching: find.byType(Scrollable),
      ),
    )
    .position;

/// The size the card's text is drawn at.
double _textSize(WidgetTester tester, String text) {
  final paragraph = tester.renderObject<RenderParagraph>(
    find.descendant(
      of: find.byType(CardSide),
      matching: find.text(text, findRichText: true),
    ),
  );
  // Markdown puts the style on a span inside the paragraph's own.
  late double fontSize;
  paragraph.text.visitChildren((span) {
    fontSize = span.style?.fontSize ?? fontSize;
    return true;
  });
  return paragraph.textScaler.scale(fontSize);
}

Future<void> _swipe(WidgetTester tester, Offset offset) async {
  await tester.timedDrag(
    find.byType(CardSide),
    offset,
    const Duration(milliseconds: 300),
  );
  await tester.pumpAndSettle();
}

/// Too tall for a phone held sideways, even at the smallest text size.
final _longList = List.generate(30, (i) => '- item $i').join('\n');

const _swipes = {
  Rating.again: Offset(-250, 0),
  Rating.hard: Offset(0, 250),
  Rating.good: Offset(250, 0),
  Rating.easy: Offset(0, -250),
};

void main() {
  testWidgets('closing the whole app mid-session throws nothing', (
    tester,
  ) async {
    final h = await _openStudy(tester, [_newCard('one')]);
    expect(h.syncPaused, isTrue);

    h.container.dispose();
    await tester.pumpWidget(const SizedBox());
    expect(tester.takeException(), isNull);
  });

  testWidgets('system back asks to end the session while cards remain', (
    tester,
  ) async {
    final h = await _openStudy(tester, [_newCard('one'), _newCard('two')]);
    await _flipAndRate(tester, LogicalKeyboardKey.digit3);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('End session?'), findsOneWidget);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.byType(StudySessionScreen), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.tap(find.text('End'));
    await tester.pumpAndSettle();

    expect(find.text('Home'), findsOneWidget);
    expect(h.cardRepo.updated, hasLength(1));
    expect(h.reviewRepo.added, hasLength(1));
    expect(h.pushes, greaterThan(0));
    expect(h.syncPaused, isFalse);
  });

  testWidgets('system back leaves a finished session without asking', (
    tester,
  ) async {
    final h = await _openStudy(tester, [_newCard('one')]);
    // Easy graduates a new card, so the session completes.
    await _flipAndRate(tester, LogicalKeyboardKey.digit4);
    expect(find.byType(SessionSummary), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(find.text('End session?'), findsNothing);
    expect(find.text('Home'), findsOneWidget);
    expect(h.reviewRepo.added, hasLength(1));
    expect(h.syncPaused, isFalse);
  });

  testWidgets('leaving without an exit handler resumes sync without throwing', (
    tester,
  ) async {
    final h = await _openStudy(tester, [_newCard('one'), _newCard('two')]);
    await _flipAndRate(tester, LogicalKeyboardKey.digit3);
    expect(h.syncPaused, isTrue);

    // Replacing the stack disposes the screen without any exit handler.
    h.router.go('/');
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Home'), findsOneWidget);
    expect(h.cardRepo.updated, hasLength(1));
    expect(h.reviewRepo.added, hasLength(1));
    expect(h.syncPaused, isFalse);
  });

  testWidgets('studies what is left of the daily new cards', (tester) async {
    final h = await _openStudy(tester, [_newCard('one')]);

    expect(h.cardRepo.newCardsAsked, 15, reason: '20 a day, 5 started');
  });

  testWidgets('studies as many new cards as it is told to', (tester) async {
    final h = await _openStudy(tester, [_newCard('one')], newCards: 40);

    expect(h.cardRepo.newCardsAsked, 40);
  });

  testWidgets('a rating is saved as soon as it is given', (tester) async {
    final h = await _openStudy(tester, [_newCard('one'), _newCard('two')]);
    await _flipAndRate(tester, LogicalKeyboardKey.digit4);

    expect(find.byType(StudySessionScreen), findsOneWidget);
    expect(h.cardRepo.updated.single.cardState, CardState.review);
    expect(h.reviewRepo.added, hasLength(1));
    expect(h.uploads, isEmpty, reason: 'uploads wait while studying');
  });

  testWidgets('leaving the app uploads all but the review undo can remove', (
    tester,
  ) async {
    final h = await _openStudy(tester, [_newCard('one'), _newCard('two')]);
    await _flipAndRate(tester, LogicalKeyboardKey.digit4);

    await _leaveAndReturn(tester);

    expect(h.uploads, [h.reviewRepo.added.single.reviewId]);
    expect(h.syncPaused, isTrue, reason: 'the session is still open');
  });

  testWidgets('finishing the session uploads it before Done is tapped', (
    tester,
  ) async {
    final h = await _openStudy(tester, [_newCard('one')]);
    await _flipAndRate(tester, LogicalKeyboardKey.digit4);

    expect(find.byType(SessionSummary), findsOneWidget);
    expect(h.uploads, [h.reviewRepo.added.single.reviewId]);
  });

  testWidgets('undo takes back a rating after the app was left', (
    tester,
  ) async {
    final card = _newCard('one');
    final h = await _openStudy(tester, [card, _newCard('two')]);
    await _flipAndRate(tester, LogicalKeyboardKey.digit4);
    await _leaveAndReturn(tester);

    await tester.tap(find.byIcon(Icons.undo));
    await tester.pumpAndSettle();

    expect(find.text('one', findRichText: true), findsOneWidget);
    expect(h.reviewRepo.added, isEmpty);
    expect(h.cardRepo.updated.last, card, reason: 'its old schedule is back');

    await _leaveAndReturn(tester);
    expect(h.uploads.last, isNull, reason: 'nothing is left to hold back');
  });

  group('turning a card back', () {
    Finder text(String text) => find.text(text, findRichText: true);

    Future<void> press(WidgetTester tester, LogicalKeyboardKey key) async {
      await tester.sendKeyEvent(key);
      await tester.pumpAndSettle();
    }

    testWidgets('Space and taps show either side', (tester) async {
      await _openStudy(tester, [_newCard('one')]);

      await press(tester, LogicalKeyboardKey.space);
      expect(text('answer'), findsOneWidget);
      await press(tester, LogicalKeyboardKey.space);
      expect(text('one'), findsOneWidget);
      expect(text('answer'), findsNothing);

      await tester.tap(find.byType(CardSide));
      await tester.pumpAndSettle();
      expect(text('answer'), findsOneWidget);
      await tester.tap(find.byType(CardSide));
      await tester.pumpAndSettle();
      expect(text('one'), findsOneWidget);
    });

    testWidgets('keys and buttons rate from the question', (tester) async {
      final h = await _openStudy(tester, [
        for (final front in ['one', 'two', 'three']) _newCard(front),
      ]);
      await press(tester, LogicalKeyboardKey.space);
      await press(tester, LogicalKeyboardKey.space);
      expect(text('one'), findsOneWidget);
      await press(tester, LogicalKeyboardKey.digit4);
      expect(h.reviewRepo.added, hasLength(1));

      await press(tester, LogicalKeyboardKey.space);
      await press(tester, LogicalKeyboardKey.space);
      expect(text('two'), findsOneWidget);
      await tester.tap(find.text('Easy'));
      await tester.pumpAndSettle();
      expect(h.reviewRepo.added, hasLength(2));
    });

    testWidgets('the next card needs a look at its own answer', (tester) async {
      final h = await _openStudy(tester, [_newCard('one'), _newCard('two')]);
      await press(tester, LogicalKeyboardKey.digit4);
      expect(h.reviewRepo.added, isEmpty);

      await press(tester, LogicalKeyboardKey.space);
      await press(tester, LogicalKeyboardKey.space);
      await press(tester, LogicalKeyboardKey.digit4);
      expect(text('two'), findsOneWidget);
      await press(tester, LogicalKeyboardKey.digit4);
      await tester.tap(find.text('Easy'), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(h.reviewRepo.added, hasLength(1));

      // So does one that comes back.
      await tester.tap(find.byIcon(Icons.undo));
      await tester.pumpAndSettle();
      expect(text('one'), findsOneWidget);
      await press(tester, LogicalKeyboardKey.digit4);
      expect(h.reviewRepo.added, isEmpty);
    });

    testWidgets('a rated card does not turn on its way out', (tester) async {
      await _openStudy(tester, [_newCard('one'), _newCard('two')]);
      await press(tester, LogicalKeyboardKey.space);

      await tester.sendKeyEvent(LogicalKeyboardKey.digit4);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 140));
      expect(text('one'), findsNothing);
      expect(text('answer'), findsOneWidget);

      await tester.pumpAndSettle();
      expect(text('two'), findsOneWidget);
    });

    testWidgets('on a phone, taps turn it and swipes rate it', (tester) async {
      final h = await _openAnswerOnPhone(tester, 'answer');
      await tester.tap(text('answer'));
      await tester.pumpAndSettle();
      expect(text('one'), findsOneWidget);

      await _swipe(tester, _swipes[Rating.hard]!);
      expect(h.reviewRepo.added.single.rating, Rating.hard);
      expect(text('two'), findsOneWidget);

      await _swipe(tester, _swipes[Rating.good]!);
      expect(h.reviewRepo.added, hasLength(1), reason: 'not turned over yet');
    });
  });

  group('the swipe help', () {
    final button = find.byTooltip('How to swipe');

    testWidgets('covers the card until tapped, and swipes do not rate', (
      tester,
    ) async {
      final h = await _openAnswerOnPhone(tester, 'answer');

      await tester.tap(button);
      await tester.pumpAndSettle();
      for (final rating in Rating.values) {
        expect(find.text(rating.label), findsOneWidget);
      }
      expect(
        tester.getRect(
          find.descendant(
            of: find.byType(SwipeHelp),
            matching: find.byType(Card),
          ),
        ),
        tester.getRect(
          find.descendant(
            of: find.byType(CardSide),
            matching: find.byType(Card),
          ),
        ),
      );
      await tester.timedDrag(
        find.byType(SwipeHelp),
        _swipes[Rating.good]!,
        const Duration(milliseconds: 300),
      );
      await tester.pumpAndSettle();
      expect(h.reviewRepo.added, isEmpty);

      await tester.tap(find.byType(SwipeHelp));
      await tester.pumpAndSettle();
      expect(find.byType(SwipeHelp), findsNothing);
      await _swipe(tester, _swipes[Rating.good]!);
      expect(h.reviewRepo.added.single.rating, Rating.good);
    });

    testWidgets('system back closes it instead of the session', (tester) async {
      await _openAnswerOnPhone(tester, 'answer');
      await tester.tap(button);
      await tester.pumpAndSettle();

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(find.byType(SwipeHelp), findsNothing);
      expect(find.text('End session?'), findsNothing);
      expect(find.byType(StudySessionScreen), findsOneWidget);
    });

    testWidgets('fits a phone held sideways, with large text', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await _openAnswerOnPhone(tester, 'answer', size: _landscape);

      await tester.tap(button);
      await tester.pumpAndSettle();

      expect(find.byType(SwipeHelp), findsOneWidget);
    });

    testWidgets('is only there on phones', (tester) async {
      await _openStudy(tester, [_newCard('one')]);
      expect(button, findsNothing);
    });
  });

  group('the progress bar', () {
    (int seen, int finished, int total) progress(WidgetTester tester) {
      final bar = tester.widget<SessionProgressBar>(
        find.byType(SessionProgressBar),
      );
      return (bar.seen, bar.finished, bar.total);
    }

    testWidgets('counts a card as seen once, and finished later', (
      tester,
    ) async {
      await _openStudy(tester, [_newCard('one'), _newCard('two')]);
      expect(progress(tester), (0, 0, 2));

      await _flipAndRate(tester, LogicalKeyboardKey.digit1);
      expect(progress(tester), (1, 0, 2));
      await _flipAndRate(tester, LogicalKeyboardKey.digit4);
      expect(progress(tester), (2, 1, 2));

      // The first card is back, before its step has passed.
      await _flipAndRate(tester, LogicalKeyboardKey.digit1);
      expect(progress(tester), (2, 1, 2));
      await _flipAndRate(tester, LogicalKeyboardKey.digit4);
      expect(progress(tester), (2, 2, 2));
    });

    testWidgets('goes back with an undo', (tester) async {
      await _openStudy(tester, [_newCard('one'), _newCard('two')]);
      await _flipAndRate(tester, LogicalKeyboardKey.digit4);
      expect(progress(tester), (1, 1, 2));

      await tester.tap(find.byIcon(Icons.undo));
      await tester.pumpAndSettle();

      expect(progress(tester), (0, 0, 2));
    });

    testWidgets('draws the finished part over the seen one', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Center(
            child: SizedBox(
              width: 200,
              child: SessionProgressBar(total: 4, seen: 3, finished: 1),
            ),
          ),
        ),
      );

      expect(
        [
          for (final bar in find.byType(GradientBox).evaluate())
            bar.size!.width,
        ],
        [150, 50],
      );
    });
  });

  testWidgets('a card whose rating fails to save can be rated again', (
    tester,
  ) async {
    final h = await _openStudy(tester, [_newCard('one'), _newCard('two')]);
    final left = tester.getRect(find.byType(CardSide)).left;
    h.cardRepo.failsToSave = true;
    await _flipAndRate(tester, LogicalKeyboardKey.digit3);
    expect(find.textContaining('Failed to save review'), findsOneWidget);
    expect(tester.getRect(find.byType(CardSide)).left, left);

    h.cardRepo.failsToSave = false;
    await tester.tap(find.text('Good'));
    await tester.pumpAndSettle();
    expect(h.cardRepo.updated, hasLength(1));
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('a swiped card whose rating fails to save comes back', (
    tester,
  ) async {
    usePhoneView(tester);
    final h = await _openStudy(tester, [
      _newCard('one'),
      _newCard('two'),
    ], touchLayout: true);
    final card = find.byType(CardSide);
    final atRest = tester.getRect(card);
    await tester.tap(card);
    await tester.pumpAndSettle();

    h.cardRepo.failsToSave = true;
    await _swipe(tester, _swipes[Rating.good]!);
    expect(find.textContaining('Failed to save review'), findsOneWidget);
    expect(tester.getRect(card), atRest);

    h.cardRepo.failsToSave = false;
    await _swipe(tester, _swipes[Rating.good]!);
    expect(h.reviewRepo.added.single.rating, Rating.good);
    expect(find.text('two', findRichText: true), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('says so when the cards fail to load', (tester) async {
    await _openStudy(tester, [_newCard('one')], failsToLoad: true);

    expect(tester.takeException(), isNull);
    expect(find.textContaining('Failed to load cards'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 1));
  });

  group('editing the card being studied', () {
    Future<void> openEditor(WidgetTester tester) async {
      await tester.tap(find.byTooltip('Edit card'));
      await tester.pumpAndSettle();
      expect(find.byType(CardFormScreen), findsOneWidget);
    }

    Future<void> editField(WidgetTester tester, int field, String text) async {
      await openEditor(tester);
      await tester.enterText(find.byType(TextFormField).at(field), text);
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
    }

    Future<void> deleteCard(WidgetTester tester) async {
      await openEditor(tester);
      await tester.tap(find.byIcon(Icons.delete_outline));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
    }

    Finder text(String text) => find.text(text, findRichText: true);

    testWidgets('shows the new text and keeps the answer open', (tester) async {
      final h = await _openStudy(tester, [
        _newCard('one', back: 'tpyo'),
        _newCard('two'),
      ]);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pumpAndSettle();

      await editField(tester, 1, 'typo');
      expect(text('typo'), findsOneWidget);
      // It would cover the rating buttons.
      expect(find.text('Card updated'), findsNothing);

      // The rating keys work again without a click.
      await tester.sendKeyEvent(LogicalKeyboardKey.digit4);
      await tester.pumpAndSettle();
      expect(h.cardRepo.updated.single.back, 'typo');
      expect(text('two'), findsOneWidget);
    });

    testWidgets('leaves the keyboard to the editor', (tester) async {
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await _openStudy(tester, [_newCard('one')]);
      await openEditor(tester);
      final focused = FocusManager.instance.primaryFocus;
      expect(
        focused!.context!.findAncestorWidgetOfExactType<TextFormField>(),
        isNotNull,
      );

      // As when a phone's keyboard opens: every screen is laid out again.
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      await tester.pumpAndSettle();
      tester
          .element(find.byType(StudySessionScreen, skipOffstage: false))
          .markNeedsBuild();
      await tester.pumpAndSettle();

      expect(FocusManager.instance.primaryFocus, focused);
    });

    testWidgets('undo keeps the edit', (tester) async {
      await _openStudy(tester, [_newCard('one'), _newCard('two')]);
      await _flipAndRate(tester, LogicalKeyboardKey.digit4);
      await editField(tester, 0, 'second');

      await tester.tap(find.byIcon(Icons.undo));
      await tester.pumpAndSettle();
      expect(text('one'), findsOneWidget);
      await _flipAndRate(tester, LogicalKeyboardKey.digit4);

      expect(text('second'), findsOneWidget);
    });

    testWidgets('leaving the editor without saving changes nothing', (
      tester,
    ) async {
      await _openStudy(tester, [_newCard('one')]);
      await openEditor(tester);
      await tester.tap(find.byIcon(Icons.arrow_back));
      await tester.pumpAndSettle();

      expect(text('one'), findsOneWidget);
      expect(find.text('Tap to reveal'), findsOneWidget);
    });

    testWidgets('a deleted card makes way for the next', (tester) async {
      final h = await _openStudy(tester, [
        _newCard('one'),
        _newCard('two', back: 'answer two'),
        _newCard('three'),
      ]);
      await _flipAndRate(tester, LogicalKeyboardKey.digit4);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pumpAndSettle();

      await deleteCard(tester);

      expect(text('three'), findsOneWidget);
      expect(find.text('Tap to reveal'), findsOneWidget);
      expect(
        tester
            .widget<IconButton>(find.widgetWithIcon(IconButton, Icons.undo))
            .onPressed,
        isNull,
      );
      expect(h.uploads, isEmpty);
    });

    testWidgets('deleting the last card ends the session', (tester) async {
      final h = await _openStudy(tester, [_newCard('one')]);

      await deleteCard(tester);

      expect(find.byType(SessionSummary), findsOneWidget);
      expect(h.uploads, [null]);
      expect(
        tester
            .widget<IconButton>(
              find.widgetWithIcon(IconButton, Icons.edit_outlined),
            )
            .onPressed,
        isNull,
      );
    });
  });

  group('hiding furigana', () {
    final sister = _newCard('妹[いもうと]', back: 'younger sister');
    final reading = find.text('いもうと');

    Future<void> press(WidgetTester tester, LogicalKeyboardKey key) async {
      await tester.sendKeyEvent(key);
      await tester.pumpAndSettle();
    }

    testWidgets('is off by default, and adds nothing to the answer', (
      tester,
    ) async {
      await _openStudy(tester, [sister]);
      expect(reading, findsOneWidget);

      await press(tester, LogicalKeyboardKey.keyF);
      expect(reading, findsOneWidget);
      await press(tester, LogicalKeyboardKey.space);
      expect(reading, findsNothing);
      expect(find.byType(Divider), findsNothing);
    });

    testWidgets('turning the card over shows it, on both sides from then on', (
      tester,
    ) async {
      await _openStudy(tester, [
        _newCard(
          'What does **の** do?\n\n妹[いもうと]**の**本',
          back: 'Links two nouns',
        ),
      ], hideFurigana: true);
      expect(reading, findsNothing);

      await press(tester, LogicalKeyboardKey.space);
      expect(
        tester.getBottomLeft(reading).dy,
        lessThan(
          tester
              .getTopLeft(find.text('Links two nouns', findRichText: true))
              .dy,
        ),
      );
      expect(
        find.textContaining('What does', findRichText: true),
        findsNothing,
      );

      await press(tester, LogicalKeyboardKey.space);
      expect(
        find.textContaining('What does', findRichText: true),
        findsOneWidget,
      );
      expect(reading, findsOneWidget);
    });

    testWidgets('F peeks at one question only, and rates nothing', (
      tester,
    ) async {
      final h = await _openStudy(tester, [
        sister,
        _newCard('姉[あね]'),
      ], hideFurigana: true);

      await press(tester, LogicalKeyboardKey.keyF);
      expect(reading, findsOneWidget);
      expect(find.text('Tap to reveal'), findsOneWidget);
      await press(tester, LogicalKeyboardKey.digit4);
      expect(h.reviewRepo.added, isEmpty);
      await press(tester, LogicalKeyboardKey.keyF);
      expect(reading, findsNothing);

      await press(tester, LogicalKeyboardKey.keyF);
      await _flipAndRate(tester, LogicalKeyboardKey.digit4);
      expect(find.text('姉', findRichText: true), findsOneWidget);
      expect(find.text('あね'), findsNothing);
    });

    testWidgets('a card seen again starts hidden again', (tester) async {
      await _openStudy(tester, [sister, _newCard('two')], hideFurigana: true);
      await _flipAndRate(tester, LogicalKeyboardKey.digit4);

      await tester.tap(find.byIcon(Icons.undo));
      await tester.pumpAndSettle();

      expect(find.text('妹', findRichText: true), findsOneWidget);
      expect(reading, findsNothing);
    });

    testWidgets('on a phone, holding the card peeks and swiping still rates', (
      tester,
    ) async {
      tester.view
        ..physicalSize = _portrait
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final h = await _openStudy(
        tester,
        [sister, _newCard('two')],
        touchLayout: true,
        hideFurigana: true,
      );

      await tester.longPress(find.byType(CardSide));
      await tester.pumpAndSettle();
      expect(reading, findsOneWidget);
      expect(find.text('Tap to reveal'), findsOneWidget);

      await tester.tap(find.byType(CardSide));
      await tester.pumpAndSettle();
      expect(find.text('younger sister', findRichText: true), findsOneWidget);
      expect(reading, findsOneWidget);
      await _swipe(tester, _swipes[Rating.good]!);
      expect(h.reviewRepo.added.single.rating, Rating.good);
    });

    testWidgets('on a phone, a long answer shrinks to fit below the reading', (
      tester,
    ) async {
      tester.view
        ..physicalSize = _portrait
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final answer = List.filled(50, 'word').join(' ');
      await _openStudy(
        tester,
        [_newCard('妹[いもうと]の本', back: answer)],
        touchLayout: true,
        hideFurigana: true,
      );
      await tester.tap(find.byType(CardSide));
      await tester.pumpAndSettle();

      expect(reading, findsOneWidget);
      expect(_textSize(tester, answer), lessThan(24));
      expect(_cardScroll(tester).maxScrollExtent, 0);
    });
  });

  testWidgets('a card shows a single line break as a new line', (tester) async {
    await _openStudy(tester, [_newCard('line one\nline two')]);

    expect(find.text('line one\nline two', findRichText: true), findsOneWidget);
  });

  testWidgets('the summary counts cards apart from ratings', (tester) async {
    await _openStudy(tester, [_newCard('one'), _newCard('two')]);
    await _flipAndRate(tester, LogicalKeyboardKey.digit1);
    for (var i = 0; i < 2; i++) {
      await _flipAndRate(tester, LogicalKeyboardKey.digit4);
    }

    expect(find.textContaining('2 cards'), findsWidgets);
    expect(find.textContaining('3 times'), findsOneWidget);
  });

  testWidgets('the summary goes back to the last card with an undo', (
    tester,
  ) async {
    await _openStudy(tester, [_newCard('one')]);
    await _flipAndRate(tester, LogicalKeyboardKey.digit4);

    await tester.tap(find.byTooltip('Undo last rating'));
    await tester.pumpAndSettle();
    expect(find.byType(SessionSummary), findsNothing);
    expect(find.text('Tap to reveal'), findsOneWidget);

    await _flipAndRate(tester, LogicalKeyboardKey.digit4);
    expect(find.byType(SessionSummary), findsOneWidget);
    expect(find.textContaining('times'), findsNothing, reason: 'rated once');
  });

  group('on a phone', () {
    // As long as a side can be. The test font is wider than a real one.
    final longText = List.filled(60, 'word').join(' ');

    testWidgets('a short card keeps the normal text size', (tester) async {
      await _openAnswerOnPhone(tester, 'answer');

      expect(_textSize(tester, 'answer'), 24);
    });

    testWidgets('a long card shrinks until it fits', (tester) async {
      await _openAnswerOnPhone(tester, longText);

      expect(_textSize(tester, longText), inInclusiveRange(15, 23));
      expect(_cardScroll(tester).maxScrollExtent, 0);
    });

    testWidgets('a shrunk card grows back when there is room', (tester) async {
      final text = List.generate(10, (i) => 'line $i').join('\n');
      await _openAnswerOnPhone(tester, text, size: _landscape);
      expect(_textSize(tester, text), lessThan(24));

      tester.view.physicalSize = _portrait;
      await tester.pumpAndSettle();

      expect(_textSize(tester, text), 24);
    });

    testWidgets("the phone's text size setting still applies", (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 1.5;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await _openAnswerOnPhone(tester, 'answer');

      expect(_textSize(tester, 'answer'), 36);
    });

    testWidgets('text already under the limit is not made smaller', (
      tester,
    ) async {
      await _openAnswerOnPhone(
        tester,
        '`code`\n\n$_longList',
        size: _landscape,
      );

      expect(_textSize(tester, 'item 0'), 15);
      expect(_textSize(tester, 'code'), closeTo(14 * 0.85, 0.01));
    });

    for (final MapEntry(key: rating, value: offset) in _swipes.entries) {
      testWidgets('a long card can be rated ${rating.name}', (tester) async {
        final h = await _openAnswerOnPhone(tester, longText);

        await _swipe(tester, offset);

        expect(h.reviewRepo.added.single.rating, rating);
      });
    }

    testWidgets('a swipe that starts on a wide code block rates', (
      tester,
    ) async {
      final code = 'print("${'wide ' * 20}");';
      final h = await _openAnswerOnPhone(tester, '```\n$code\n```');

      await tester.timedDrag(
        find.text(code, findRichText: true),
        const Offset(-250, 0),
        const Duration(milliseconds: 300),
      );
      await tester.pumpAndSettle();

      expect(h.reviewRepo.added.single.rating, Rating.again);
    });

    testWidgets('a card that still scrolls has no buttons and rates sideways', (
      tester,
    ) async {
      final h = await _openAnswerOnPhone(tester, _longList, size: _landscape);
      expect(_textSize(tester, 'item 0'), 15);
      final scroll = _cardScroll(tester);
      expect(scroll.maxScrollExtent, greaterThan(0));
      expect(find.text('Again'), findsNothing);

      scroll.jumpTo(scroll.maxScrollExtent / 2);
      await tester.pump();
      await _swipe(tester, const Offset(-300, 0));

      expect(h.reviewRepo.added.single.rating, Rating.again);
    });

    testWidgets('a scrolling card rates Hard when pulled down at the top', (
      tester,
    ) async {
      final h = await _openAnswerOnPhone(tester, _longList, size: _landscape);

      await _swipe(tester, const Offset(0, 150));

      expect(h.reviewRepo.added.single.rating, Rating.hard);
    });

    testWidgets('a scrolling card rates Easy when pushed up at the end', (
      tester,
    ) async {
      final h = await _openAnswerOnPhone(tester, _longList, size: _landscape);
      final scroll = _cardScroll(tester);
      scroll.jumpTo(scroll.maxScrollExtent);
      await tester.pump();

      await _swipe(tester, const Offset(0, -150));

      expect(h.reviewRepo.added.single.rating, Rating.easy);
    });

    testWidgets('a swipe that scrolls never rates, even past the edge', (
      tester,
    ) async {
      final h = await _openAnswerOnPhone(tester, _longList, size: _landscape);
      final scroll = _cardScroll(tester);

      // From the top, up scrolls.
      await _swipe(tester, const Offset(0, -150));
      expect(scroll.pixels, greaterThan(0));

      // From just short of each edge, well past it.
      scroll.jumpTo(scroll.maxScrollExtent - 20);
      await tester.pump();
      await _swipe(tester, const Offset(0, -300));
      expect(scroll.pixels, scroll.maxScrollExtent);

      scroll.jumpTo(20);
      await tester.pump();
      await _swipe(tester, const Offset(0, 300));
      expect(scroll.pixels, 0);

      expect(h.reviewRepo.added, isEmpty);
    });

    testWidgets('a scrolling question scrolls and cannot be rated', (
      tester,
    ) async {
      tester.view
        ..physicalSize = _landscape
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final h = await _openStudy(tester, [
        _newCard(_longList),
      ], touchLayout: true);

      await _swipe(tester, const Offset(0, 150));
      expect(h.reviewRepo.added, isEmpty);

      await _swipe(tester, const Offset(0, -150));
      expect(_cardScroll(tester).pixels, greaterThan(0));
      expect(h.reviewRepo.added, isEmpty);
    });
  });

  group('on desktop', () {
    const sentence = 'Which particle marks a place?';

    Future<void> openInWindow(
      WidgetTester tester,
      String front, {
      Size window = const Size(1780, 1026),
    }) async {
      tester.view
        ..physicalSize = window
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await _openStudy(tester, [_newCard(front), _newCard('two')]);
    }

    testWidgets('the card keeps its size in a big window', (tester) async {
      await openInWindow(tester, 'one');

      final card = tester.getRect(find.byType(CardSide));
      expect(card.width, lessThanOrEqualTo(820));
      expect(card.height, 520);
      expect(card.center.dx, 1780 / 2);

      // The rating buttons sit right below it, no wider than the card.
      final again = tester.getRect(
        find.widgetWithText(ElevatedButton, 'Again'),
      );
      final easy = tester.getRect(find.widgetWithText(ElevatedButton, 'Easy'));
      expect(again.left, card.left);
      expect(easy.right, card.right);
      expect(again.top - card.bottom, lessThan(50));
    });

    testWidgets('the smallest window still fits the card and its buttons', (
      tester,
    ) async {
      await openInWindow(tester, 'one', window: const Size(400, 464));

      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.byType(CardSide)).height, greaterThan(150));
    });

    testWidgets('a word is large, and a sentence less so', (tester) async {
      await openInWindow(tester, 'one');
      expect(_textSize(tester, 'one'), 60);

      await openInWindow(tester, sentence);
      expect(_textSize(tester, sentence), inExclusiveRange(24, 60));
      expect(_cardScroll(tester).maxScrollExtent, 0);
    });

    testWidgets('code grows with the text around it', (tester) async {
      await openInWindow(tester, 'ls\n```\ncode\n```');

      final growth = _textSize(tester, 'ls') / 24;
      expect(growth, greaterThan(1));
      expect(_textSize(tester, 'code'), closeTo(14 * 0.85 * growth, 0.01));
    });

    testWidgets('sliding a rated card away does not rebuild it', (
      tester,
    ) async {
      await openInWindow(tester, 'one');
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pumpAndSettle();

      final card = tester.widget(find.byType(CardSide));
      final left = tester.getRect(find.byType(CardSide)).left;
      await tester.sendKeyEvent(LogicalKeyboardKey.digit3);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));
      expect(tester.getRect(find.byType(CardSide)).left, lessThan(left));
      expect(tester.widget(find.byType(CardSide)), same(card));

      await tester.pumpAndSettle();
      expect(find.text('two', findRichText: true), findsOneWidget);
      expect(tester.getRect(find.byType(CardSide)).left, left);
    });

    testWidgets('a long card keeps the normal text size and scrolls', (
      tester,
    ) async {
      await openInWindow(tester, _longList);

      expect(_textSize(tester, 'item 0'), 24);
      expect(_cardScroll(tester).maxScrollExtent, greaterThan(0));
    });
  });

  for (final bar in [0.0, 34.0, 48.0]) {
    testWidgets('the card stays above a bottom bar of $bar', (tester) async {
      usePhoneView(tester, bottomBar: bar);
      await _openStudy(tester, [_newCard('one')], touchLayout: true);
      final screen = tester.view.physicalSize.height;
      final card = find.byType(CardSide);
      final background = find.ancestor(
        of: card,
        matching: find.byType(GradientBox),
      );

      expect(tester.getRect(card).bottom, screen - bar - Spacing.md);
      expect(
        tester.getRect(background).bottom,
        screen,
        reason: 'the background goes on behind the bar',
      );
    });
  }
}
