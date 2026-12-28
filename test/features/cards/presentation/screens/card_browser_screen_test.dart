import 'package:lapse/features/study/data/review_repository_provider.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:lapse/core/sync/sync_service.dart';
import 'package:lapse/features/cards/data/card_repository_provider.dart';
import 'package:lapse/features/cards/domain/card_tags.dart';
import 'package:lapse/features/cards/domain/flashcard.dart';
import 'package:lapse/features/cards/presentation/screens/card_browser_screen.dart';
import 'package:lapse/features/cards/presentation/screens/card_form_screen.dart';
import 'package:lapse/features/decks/data/deck_repository_provider.dart';
import 'package:lapse/features/decks/domain/deck_with_counts.dart';
import 'package:lapse/features/study/application/fsrs_service.dart';
import 'package:lapse/features/study/domain/rating.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Keeps cards in memory with the real repository's write rules.
class _FakeCardRepository extends CardRepository {
  final Map<String, Flashcard> rows = {};

  @override
  Future<List<Flashcard>> getAllCards() async => [
    for (final card in rows.values)
      if (!card.isDeleted) card,
  ];

  @override
  Future<bool> frontExistsInDeck({
    required String front,
    required String deckId,
    String? excludeCardId,
  }) async => false;

  @override
  Future<List<String>> getAllTags() async => CardTags.tidy([
    for (final card in rows.values)
      if (!card.isDeleted) ...card.tags,
  ]);

  @override
  Future<Flashcard> update(Flashcard card) async => rows[card.cardId] = card;

  @override
  Future<bool> updateText(
    String cardId, {
    required String front,
    required String back,
    required List<String> tags,
  }) async {
    final row = rows[cardId];
    if (row == null || row.isDeleted) return false;
    rows[cardId] = row.copyWith(front: front, back: back, tags: tags);
    return true;
  }

  @override
  Future<void> delete(String cardId) async =>
      rows[cardId] = rows[cardId]!.copyWith(isDeleted: true);
}

class _FakeDeckRepository extends DeckRepository {
  @override
  Future<List<DeckWithCounts>> getDecksWithCounts({String? parentId}) async =>
      [];
}

class _FakeReviewRepository extends ReviewRepository {
  @override
  Future<int> countNewCardsStarted({required DateTime since}) async => 0;
}

class _FakeSyncServiceNotifier extends SyncServiceNotifier {
  @override
  SyncState build() => const SyncState();

  @override
  void schedulePush() {}
}

void main() {
  late _FakeCardRepository repo;
  late GoRouter router;

  Future<void> pumpApp(WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    repo = _FakeCardRepository();
    router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (context, state) => const Scaffold(body: Text('Home')),
        ),
        GoRoute(
          path: '/cards',
          builder: (context, state) => const CardBrowserScreen(),
        ),
        GoRoute(
          path: '/deck/:deckId/card/:cardId',
          builder: (context, state) => CardFormScreen(
            deckId: state.pathParameters['deckId']!,
            card: state.extra as Flashcard?,
          ),
        ),
      ],
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          cardRepositoryProvider.overrideWith((ref) => repo),
          deckRepositoryProvider.overrideWith((ref) => _FakeDeckRepository()),
          reviewRepositoryProvider.overrideWith(
            (ref) => _FakeReviewRepository(),
          ),
          syncServiceProvider.overrideWith(_FakeSyncServiceNotifier.new),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
  }

  Flashcard seed(String front) {
    final card = Flashcard.newCard(deckId: 'd1', front: front, back: 'back');
    return repo.rows[card.cardId] = card;
  }

  Future<void> openAllCards(WidgetTester tester) async {
    router.push('/cards');
    await tester.pumpAndSettle();
  }

  /// Lets toasts close and their shared overlay go. The toast package keeps it
  /// in a global, so a leftover one would swallow the next test's toast.
  Future<void> settleToasts(WidgetTester tester) async {
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 1));
  }

  Future<void> saveFront(WidgetTester tester, String front) async {
    await tester.enterText(find.byType(TextFormField).first, front);
    await tester.tap(find.widgetWithText(ElevatedButton, 'Save'));
    await tester.pumpAndSettle();
    await settleToasts(tester);
  }

  testWidgets('filters by tag, once there are any', (tester) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpApp(tester);
    final eat = seed('eat');
    seed('house');
    await openAllCards(tester);
    await tester.tap(find.byTooltip('Toggle filters'));
    await tester.pumpAndSettle();
    expect(find.text('Tags:'), findsNothing);

    router.pop();
    await tester.pumpAndSettle();
    repo.rows[eat.cardId] = eat.copyWith(tags: ['verb']);
    await openAllCards(tester);
    await tester.tap(find.byTooltip('Toggle filters'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilterChip, 'verb'));
    await tester.pumpAndSettle();

    expect(find.text('eat'), findsOneWidget);
    expect(find.text('house'), findsNothing);
    expect(find.text('1 card (All Decks, verb)'), findsOneWidget);
  });

  testWidgets('shows changes made since it was last open', (tester) async {
    await pumpApp(tester);
    final card = seed('before');
    await openAllCards(tester);
    router.pop();
    await tester.pumpAndSettle();

    repo.rows[card.cardId] = card.copyWith(front: 'after');
    await openAllCards(tester);

    expect(find.text('after'), findsOneWidget);
    expect(find.text('before'), findsNothing);
  });

  testWidgets('shows an edit on return and keeps the card\'s schedule', (
    tester,
  ) async {
    await pumpApp(tester);
    final card = seed('teh card');
    await openAllCards(tester);
    await tester.tap(find.text('teh card'));
    await tester.pumpAndSettle();

    // The card is rated elsewhere while the editor holds an older copy.
    final rated = FsrsService().processReview(card, Rating.easy).updatedCard;
    repo.rows[card.cardId] = rated;
    await saveFront(tester, 'the card');

    final saved = repo.rows[card.cardId]!;
    expect(saved.front, 'the card');
    expect(saved.reps, 1);
    expect(saved.cardState, CardState.review);
    expect(saved.dueDate, rated.dueDate);
    expect(find.text('the card'), findsOneWidget);
    expect(find.text('teh card'), findsNothing);
  });

  testWidgets('drops a card deleted from its editor', (tester) async {
    await pumpApp(tester);
    seed('unwanted');
    await openAllCards(tester);
    await tester.tap(find.text('unwanted'));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.delete_outline));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();

    expect(find.byType(CardBrowserScreen), findsOneWidget);
    expect(find.text('unwanted'), findsNothing);
  });

  testWidgets('saving a card that was deleted meanwhile says so and keeps the '
      'text on screen', (tester) async {
    await pumpApp(tester);
    final card = seed('card');
    await openAllCards(tester);
    await tester.tap(find.text('card'));
    await tester.pumpAndSettle();

    repo.rows[card.cardId] = card.copyWith(isDeleted: true);
    await tester.enterText(find.byType(TextFormField).first, 'new text');
    await tester.tap(find.widgetWithText(ElevatedButton, 'Save'));
    // The toast appears a few frames after the save.
    for (var i = 0; i < 3; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }

    expect(find.textContaining('was deleted'), findsOneWidget);
    expect(find.byType(CardFormScreen), findsOneWidget);
    expect(find.text('new text'), findsOneWidget);
    expect(repo.rows[card.cardId]!.isDeleted, isTrue);
    await settleToasts(tester);
  });
}
