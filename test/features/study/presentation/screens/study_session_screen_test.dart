import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:lapse/core/sync/sync_service.dart';
import 'package:lapse/features/cards/data/card_repository_provider.dart';
import 'package:lapse/features/cards/domain/flashcard.dart';
import 'package:lapse/features/notifications/application/due_reminder_scheduler.dart';
import 'package:lapse/features/notifications/presentation/providers/notification_providers.dart';
import 'package:lapse/features/study/data/review_repository_provider.dart';
import 'package:lapse/features/study/domain/review.dart';
import 'package:lapse/features/study/presentation/screens/study_session_screen.dart';

class _FakeCardRepository extends CardRepository {
  _FakeCardRepository(this._dueCards);

  final List<Flashcard> _dueCards;
  final List<Flashcard> updated = [];

  @override
  Future<List<Flashcard>> getDueCards(String deckId, {DateTime? asOf}) async =>
      _dueCards;

  @override
  Future<Flashcard> update(Flashcard card) async {
    updated.add(card);
    return card;
  }
}

class _FakeReviewRepository extends ReviewRepository {
  final List<Review> added = [];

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

  @override
  void pause() => state = state.copyWith(isPaused: true);

  @override
  void resume() => state = state.copyWith(isPaused: false);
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
Future<_Harness> _openStudy(WidgetTester tester, List<Flashcard> cards) async {
  final cardRepo = _FakeCardRepository(cards);
  final reviewRepo = _FakeReviewRepository();
  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (context, state) => const Scaffold(body: Text('Home')),
      ),
      GoRoute(
        path: '/study',
        builder: (context, state) =>
            const StudySessionScreen(deckName: 'Deck', deckIds: ['d1']),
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

Flashcard _newCard(String front) =>
    Flashcard.newCard(deckId: 'd1', front: front, back: 'answer');

void main() {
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
    expect(find.text('Session Complete!'), findsOneWidget);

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

    expect(find.text('Session Complete!'), findsOneWidget);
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

  testWidgets('a card shows a single line break as a new line', (tester) async {
    await _openStudy(tester, [_newCard('line one\nline two')]);

    expect(find.text('line one\nline two', findRichText: true), findsOneWidget);
  });

  testWidgets('the summary counts one card in the singular', (tester) async {
    await _openStudy(tester, [_newCard('one')]);
    await _flipAndRate(tester, LogicalKeyboardKey.digit4);

    expect(find.text('You reviewed 1 card'), findsOneWidget);
  });
}
