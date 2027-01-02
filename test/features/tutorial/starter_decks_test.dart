import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:lapse/core/sync/sync_service.dart';
import 'package:lapse/core/theme/app_theme.dart';
import 'package:lapse/features/cards/data/card_repository_provider.dart';
import 'package:lapse/features/cards/domain/flashcard.dart';
import 'package:lapse/features/cards/domain/furigana.dart';
import 'package:lapse/features/decks/data/deck_repository_provider.dart';
import 'package:lapse/features/decks/domain/deck.dart';
import 'package:lapse/features/import_export/data/import_service_provider.dart';
import 'package:lapse/features/tutorial/presentation/providers/starter_decks_provider.dart';
import 'package:lapse/features/tutorial/presentation/screens/starter_decks_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';

final _spanish = Deck.create(deckName: 'Spanish basics');

class _FakeDeckRepository extends DeckRepository {
  _FakeDeckRepository(this.decks);

  final List<Deck> decks;

  @override
  Future<List<Deck>> getAll() async => decks;

  @override
  Future<Deck?> findChild(
    String name, {
    String? parentId,
    Transaction? txn,
  }) async => decks.where((deck) => deck.deckName == name).firstOrNull;
}

class _FakeCardRepository extends CardRepository {
  List<Flashcard> cards = [];

  @override
  Future<int> countAll() async => cards.length;

  @override
  Future<List<Flashcard>> getByDeckId(
    String deckId, {
    int? limit,
    int? offset,
    Transaction? txn,
  }) async => cards;
}

/// Records the cards it's asked to write instead of writing them.
class _RecordingImportService extends DeckImportService {
  _RecordingImportService(super.deckRepository, super.cardRepository);

  List<CardData>? written;

  @override
  Future<int> commit(ImportPlan plan) async {
    written = plan.cards;
    return plan.cards.length;
  }
}

class _FakeSyncServiceNotifier extends SyncServiceNotifier {
  int pushes = 0;

  @override
  SyncState build() => const SyncState();

  @override
  void schedulePush() => pushes++;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  SharedPreferences.setMockInitialValues({});

  late _FakeDeckRepository decks;
  late _FakeCardRepository cards;
  late _RecordingImportService service;
  late ProviderContainer container;

  setUp(() async {
    decks = _FakeDeckRepository([]);
    cards = _FakeCardRepository();
    service = _RecordingImportService(decks, cards);
    container = ProviderContainer(
      overrides: [
        deckRepositoryProvider.overrideWithValue(decks),
        cardRepositoryProvider.overrideWithValue(cards),
        deckImportServiceProvider.overrideWithValue(service),
        syncServiceProvider.overrideWith(_FakeSyncServiceNotifier.new),
      ],
    );
    addTearDown(container.dispose);
    // Reading the asset takes real time, which widget tests don't have.
    container.listen(starterDecksProvider, (_, _) {});
    await container.read(starterDecksProvider.future);
  });

  test('five decks of ten different cards, all of them readable', () {
    final decks = container.read(starterDecksProvider).requireValue;

    expect(decks, hasLength(5));
    for (final MapEntry(key: name, value: cards) in decks.entries) {
      expect(cards, hasLength(10), reason: name);
      final fronts = {for (final card in cards) withoutFurigana(card.front)};
      expect(fronts, hasLength(10), reason: name);
      expect(fronts.join(), isNot(contains('[')), reason: 'a broken reading');
    }
  });

  /// Opens the screen on top of another one, and returns what it pops with.
  Future<List<bool?>> open(WidgetTester tester) async {
    final popped = <bool?>[];
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(
          theme: AppTheme.dark,
          routerConfig: GoRouter(
            routes: [
              GoRoute(
                path: '/',
                builder: (context, _) => Scaffold(
                  body: TextButton(
                    onPressed: () async =>
                        popped.add(await context.push<bool>('/starters')),
                    child: const Text('Open'),
                  ),
                ),
              ),
              GoRoute(
                path: '/starters',
                builder: (_, _) => const StarterDecksScreen(),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    return popped;
  }

  /// Lets a toast finish, or the next test's never appears.
  Future<void> settleToasts(WidgetTester tester) async {
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
  }

  testWidgets('adds the decks that are picked', (tester) async {
    final popped = await open(tester);
    expect(find.text('Pick as many as you like'), findsOneWidget);

    for (final name in ['French basics', 'Spanish basics', 'German basics']) {
      await tester.tap(find.text(name));
      await tester.pump();
    }
    await tester.tap(find.text('German basics'));
    await tester.pump();
    await tester.tap(find.text('Add 2 decks'));
    await tester.pumpAndSettle();

    expect(service.written, hasLength(20));
    expect(
      {for (final card in service.written!) card.path},
      {'French basics', 'Spanish basics'},
    );
    final sync = container.read(syncServiceProvider.notifier);
    expect((sync as _FakeSyncServiceNotifier).pushes, 1);
    expect(popped, [true]);
    await settleToasts(tester);
  });

  testWidgets('adds no card twice', (tester) async {
    decks.decks.add(_spanish);
    cards.cards = [
      Flashcard.newCard(deckId: _spanish.deckId, front: 'hola', back: 'hi'),
    ];
    await open(tester);

    await tester.tap(find.text('Spanish basics'));
    await tester.pump();
    await tester.tap(find.text('Add 1 deck'));
    await tester.pumpAndSettle();

    expect(service.written, hasLength(9));
    await settleToasts(tester);
  });
}
