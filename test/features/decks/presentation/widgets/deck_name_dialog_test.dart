import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:lapse/core/sync/sync_service.dart';
import 'package:lapse/features/decks/data/deck_repository_provider.dart';
import 'package:lapse/features/decks/domain/deck.dart';
import 'package:lapse/features/decks/presentation/screens/deck_form_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite/sqflite.dart';

class _FakeDeckRepository extends DeckRepository {
  final List<String> created = [];

  @override
  Future<bool> nameExistsAtLevel({
    required String name,
    String? parentId,
    String? excludeDeckId,
  }) async => false;

  @override
  Future<Deck> create(Deck deck, {Transaction? txn}) async {
    created.add(deck.deckName);
    return deck;
  }
}

class _FakeSyncServiceNotifier extends SyncServiceNotifier {
  @override
  SyncState build() => const SyncState();

  @override
  void schedulePush() {}
}

void main() {
  late _FakeDeckRepository repo;

  Future<void> createDeck(WidgetTester tester, String name) async {
    repo = _FakeDeckRepository();
    final router = GoRouter(
      routes: [
        GoRoute(path: '/', builder: (_, _) => const Scaffold()),
        GoRoute(path: '/new', builder: (_, _) => const DeckFormScreen()),
      ],
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          deckRepositoryProvider.overrideWith((ref) => repo),
          syncServiceProvider.overrideWith(_FakeSyncServiceNotifier.new),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    router.push('/new');
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), name);
    await tester.tap(find.text('Create'));
    await tester.pumpAndSettle();
  }

  // Imports and exports write a sub-deck as "Parent::Child", so these names
  // would come back as other decks.
  for (final name in ['Spanish::Verbs', '::', 'Spanish:', 'Spanish: ']) {
    testWidgets('refuses the name "$name"', (tester) async {
      await createDeck(tester, name);

      expect(find.textContaining("can't contain"), findsOneWidget);
      expect(repo.created, isEmpty);
    });
  }

  testWidgets('allows a colon inside a name', (tester) async {
    await createDeck(tester, 'Spanish: Verbs');

    expect(repo.created, ['Spanish: Verbs']);
    expect(find.byType(DeckFormScreen), findsNothing);
  });
}
