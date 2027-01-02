import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lapse/core/sync/sync_service.dart';
import 'package:lapse/features/decks/data/deck_repository_provider.dart';
import 'package:lapse/features/decks/domain/deck.dart';
import 'package:lapse/features/decks/presentation/widgets/deck_name_dialog.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite/sqflite.dart';

final _deck = Deck.create(deckName: 'Spanish');

class _FakeDeckRepository extends DeckRepository {
  final List<Deck> created = [];
  final Map<String, String> renamed = {};
  Set<String> taken = {};
  bool deckWasDeleted = false;
  bool fails = false;

  @override
  Future<bool> nameExistsAtLevel({
    required String name,
    String? parentId,
    String? excludeDeckId,
  }) async => taken.contains(name);

  @override
  Future<Deck> create(Deck deck, {Transaction? txn}) async {
    if (fails) throw StateError('disk full');
    created.add(deck);
    return deck;
  }

  @override
  Future<bool> rename(String deckId, String name) async {
    if (deckWasDeleted) return false;
    renamed[deckId] = name;
    return true;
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
  late _FakeDeckRepository repo;
  late _FakeSyncServiceNotifier sync;

  setUp(() {
    repo = _FakeDeckRepository();
    sync = _FakeSyncServiceNotifier();
  });

  Future<void> open(
    WidgetTester tester,
    Future<void> Function(BuildContext) show,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          deckRepositoryProvider.overrideWithValue(repo),
          syncServiceProvider.overrideWith(() => sync),
        ],
        child: const MaterialApp(home: Scaffold()),
      ),
    );
    show(tester.element(find.byType(Scaffold)));
    await tester.pumpAndSettle();
  }

  Future<void> submit(WidgetTester tester, String name) async {
    await tester.enterText(find.byType(TextField), name);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
  }

  // Imports and exports write a sub-deck as "Parent::Child", so these names
  // would come back as other decks.
  for (final name in ['Spanish::Verbs', '::', 'Spanish:', 'Spanish: ']) {
    testWidgets('refuses the name "$name"', (tester) async {
      await open(tester, DeckNameDialog.create);
      await submit(tester, name);

      expect(find.textContaining("can't contain"), findsOneWidget);
      expect(repo.created, isEmpty);
    });
  }

  testWidgets('creates a deck, and allows a colon inside its name', (
    tester,
  ) async {
    await open(tester, DeckNameDialog.create);
    expect(find.text('New deck'), findsOneWidget);
    await tester.enterText(find.byType(TextField), ' Spanish: Verbs ');
    await tester.tap(find.text('Create'));
    await tester.pumpAndSettle();

    expect(repo.created.single.deckName, 'Spanish: Verbs');
    expect(repo.created.single.parentId, isNull);
    expect(sync.pushes, 1);
    expect(find.byType(DeckNameDialog), findsNothing);
  });

  testWidgets('says which deck a new one goes into', (tester) async {
    await open(tester, (c) => DeckNameDialog.create(c, parent: _deck));
    expect(find.text('New deck in Spanish'), findsOneWidget);
    await submit(tester, 'Verbs');

    expect(repo.created.single.parentId, _deck.deckId);
  });

  testWidgets('renames a deck', (tester) async {
    await open(tester, (c) => DeckNameDialog.rename(c, _deck));
    expect(find.text('Rename deck'), findsOneWidget);
    expect(find.text('Spanish'), findsOneWidget);
    await submit(tester, 'Español');

    expect(repo.renamed, {_deck.deckId: 'Español'});
    expect(sync.pushes, 1);
    expect(find.byType(DeckNameDialog), findsNothing);
  });

  testWidgets('asks for another name if it is taken, and keeps the cursor', (
    tester,
  ) async {
    repo.taken = {'Spanish'};
    await open(tester, DeckNameDialog.create);
    await submit(tester, 'Spanish');

    final problem = find.text('A deck with this name already exists here');
    expect(problem, findsOneWidget);
    expect(repo.created, isEmpty);
    expect(tester.testTextInput.isVisible, isTrue);

    await tester.enterText(find.byType(TextField), 'Spanish 2');
    await tester.pumpAndSettle();
    expect(problem, findsNothing);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(repo.created.single.deckName, 'Spanish 2');
  });

  testWidgets('stays open and says why if saving fails', (tester) async {
    repo.fails = true;
    await open(tester, DeckNameDialog.create);
    await submit(tester, 'Spanish');
    expect(find.textContaining('disk full'), findsOneWidget);

    repo.fails = false;
    await submit(tester, 'Spanish');
    expect(repo.created, hasLength(1));
    expect(find.byType(DeckNameDialog), findsNothing);
  });

  testWidgets('says so if the deck was deleted meanwhile', (tester) async {
    repo.deckWasDeleted = true;
    await open(tester, (c) => DeckNameDialog.rename(c, _deck));
    await submit(tester, 'Español');

    expect(find.textContaining('This deck was deleted'), findsOneWidget);
    expect(sync.pushes, 0);
  });

  testWidgets('counts the characters left near the limit', (tester) async {
    await open(tester, DeckNameDialog.create);
    await tester.enterText(find.byType(TextField), 'a' * 39);
    await tester.pump();
    expect(find.textContaining('left'), findsNothing);

    await tester.enterText(find.byType(TextField), 'a' * 47);
    await tester.pump();
    expect(find.text('3 left'), findsOneWidget);
  });

  testWidgets('fits a phone held sideways with the keyboard open', (
    tester,
  ) async {
    tester.view
      ..physicalSize = const Size(667, 375)
      ..devicePixelRatio = 1
      ..viewInsets = const FakeViewPadding(bottom: 200);
    addTearDown(tester.view.reset);
    final parent = Deck.create(deckName: 'a b ' * 12);
    await open(tester, (c) => DeckNameDialog.create(c, parent: parent));
    await submit(tester, '');

    expect(tester.takeException(), isNull);
    expect(find.text('Name is required'), findsOneWidget);
  });
}
