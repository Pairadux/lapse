import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:lapse/core/sync/sync_service.dart';
import 'package:lapse/features/cards/data/card_repository.dart';
import 'package:lapse/features/cards/domain/flashcard.dart';
import 'package:lapse/features/decks/data/deck_repository_provider.dart';
import 'package:lapse/features/decks/domain/deck.dart';
import 'package:lapse/features/import_export/data/import_service_provider.dart';
import 'package:lapse/features/import_export/domain/ai_import_prompt.dart';
import 'package:lapse/features/import_export/presentation/screens/import_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite/sqflite.dart';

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
  }) async => decks
      .where((d) => d.deckName == name && d.parentId == parentId)
      .firstOrNull;
}

class _FakeCardRepository extends CardRepository {
  _FakeCardRepository(this.cardsByDeck, this.cardCount);

  final Map<String, List<Flashcard>> cardsByDeck;
  final int cardCount;

  @override
  Future<int> countAll() async => cardCount;

  @override
  Future<List<Flashcard>> getByDeckId(
    String deckId, {
    int? limit,
    int? offset,
    Transaction? txn,
  }) async => cardsByDeck[deckId] ?? [];
}

/// Plans for real against the fakes, and records the plan it's asked to
/// commit instead of writing it.
class _RecordingImportService extends DeckImportService {
  _RecordingImportService(super.deckRepository, super.cardRepository);

  ImportPlan? committed;

  @override
  Future<int> commit(ImportPlan plan) async {
    committed = plan;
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

class _Harness {
  _Harness(this.service, this.sync);

  final _RecordingImportService service;
  final _FakeSyncServiceNotifier sync;
  bool? popped;
}

Finder get _importButton => find.byType(ElevatedButton);

bool _importEnabled(WidgetTester tester) =>
    tester.widget<ElevatedButton>(_importButton).onPressed != null;

/// Opens the import screen from a home route, so its pop result is seen.
Future<_Harness> _pumpImportScreen(
  WidgetTester tester, {
  List<Deck> decks = const [],
  Map<String, List<Flashcard>> cardsByDeck = const {},
  int cardCount = 0,
}) async {
  tester.view.physicalSize = const Size(800, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  final deckRepo = _FakeDeckRepository(decks);
  final harness = _Harness(
    _RecordingImportService(
      deckRepo,
      _FakeCardRepository(cardsByDeck, cardCount),
    ),
    _FakeSyncServiceNotifier(),
  );
  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (context, state) => Scaffold(
          body: TextButton(
            onPressed: () async =>
                harness.popped = await context.push<bool>('/import'),
            child: const Text('open'),
          ),
        ),
      ),
      GoRoute(
        path: '/import',
        builder: (context, state) => const ImportScreen(),
      ),
    ],
  );

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        deckRepositoryProvider.overrideWithValue(deckRepo),
        deckImportServiceProvider.overrideWithValue(harness.service),
        syncServiceProvider.overrideWith(() => harness.sync),
      ],
      child: MaterialApp.router(routerConfig: router),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
  return harness;
}

/// Types [text] into the box and waits out the typing pause.
Future<void> _enterText(WidgetTester tester, String text) async {
  await tester.enterText(find.byType(TextField), text);
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pump();
}

/// Lets toasts close, so no timer outlives the test.
Future<void> _settleToasts(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 5));
  await tester.pumpAndSettle();
}

String _decksJson(List<Map<String, Object>> decks) =>
    jsonEncode({'decks': decks});

void main() {
  final clipboard = <String, Object?>{};

  setUp(() {
    clipboard.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.setData') {
            clipboard['text'] = (call.arguments as Map)['text'];
          } else if (call.method == 'Clipboard.getData') {
            return {'text': clipboard['text']};
          }
          return null;
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
  });

  testWidgets('previews pasted cards, then imports exactly that', (
    tester,
  ) async {
    final harness = await _pumpImportScreen(tester);

    await tester.enterText(
      find.byType(TextField),
      _decksJson([
        {
          'deck': 'Spanish::Verbs',
          'cards': [
            {'front': 'hablar', 'back': 'to speak'},
            {'front': 'comer', 'back': 'to eat'},
            {'front': 'vivir', 'back': ''},
          ],
        },
      ]),
    );
    await tester.pump();
    expect(_importEnabled(tester), isFalse, reason: 'preview not ready yet');

    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();
    expect(find.text('2 cards into 1 deck'), findsOneWidget);
    expect(find.text('New decks: Spanish, Spanish::Verbs'), findsOneWidget);
    expect(find.text("1 entry can't be imported:"), findsOneWidget);
    expect(find.text('Deck 1, card 3: back is empty'), findsOneWidget);

    await tester.tap(find.text('Import 2 cards'));
    await tester.pumpAndSettle();

    expect(harness.service.committed?.cards.map((c) => c.front), [
      'hablar',
      'comer',
    ]);
    expect(harness.sync.pushes, 1);
    expect(harness.popped, isTrue);
    await _settleToasts(tester);
  });

  testWidgets('says why text cannot be imported and keeps Import off', (
    tester,
  ) async {
    await _pumpImportScreen(tester);

    await _enterText(tester, '{"decks": [');

    expect(
      find.textContaining("Can't import: the JSON isn't valid"),
      findsOneWidget,
    );
    expect(_importEnabled(tester), isFalse);
  });

  testWidgets('skipping duplicates updates the preview', (tester) async {
    final spanish = Deck.create(deckName: 'Spanish');
    await _pumpImportScreen(
      tester,
      decks: [spanish],
      cardsByDeck: {
        spanish.deckId: [
          Flashcard.newCard(deckId: spanish.deckId, front: 'uno', back: '1'),
        ],
      },
    );

    await _enterText(tester, 'Spanish,uno,one\nSpanish,dos,two');
    expect(find.text('2 cards into 1 deck'), findsOneWidget);

    await tester.tap(find.text('Skip duplicate cards'));
    await tester.pumpAndSettle();

    expect(find.text('1 card into 1 deck'), findsOneWidget);
    expect(find.text('1 duplicate left out'), findsOneWidget);
  });

  testWidgets('copies the AI instructions, and pastes from the clipboard', (
    tester,
  ) async {
    await _pumpImportScreen(tester);

    await tester.tap(find.text('Copy AI instructions'));
    await tester.pump();
    expect(clipboard['text'], aiImportPrompt);

    clipboard['text'] = 'French,un,one';
    await tester.tap(find.text('Paste'));
    await tester.pumpAndSettle();

    expect(find.text('1 card into 1 deck'), findsOneWidget);
    expect(find.text('New deck: French'), findsOneWidget);
    await _settleToasts(tester);
  });

  group('account limits', () {
    final decks = [
      for (var i = 0; i < 99; i++) Deck.create(deckName: 'Deck $i'),
    ];
    const card = {'front': 'uno', 'back': 'one'};

    testWidgets('warns about an import that goes over', (tester) async {
      await _pumpImportScreen(tester, decks: decks, cardCount: 9999);
      await _enterText(
        tester,
        _decksJson([
          {
            'deck': 'New::Sub',
            'cards': [
              card,
              {'front': 'dos', 'back': 'two'},
            ],
          },
        ]),
      );

      expect(
        find.textContaining('would make 101 decks, but only 100 can sync'),
        findsOneWidget,
      );
      expect(
        find.textContaining('would make 10001 cards, but only 10000 can sync'),
        findsOneWidget,
      );
      expect(_importEnabled(tester), isTrue, reason: "it's only a warning");
    });

    testWidgets('says nothing about one that just fits', (tester) async {
      await _pumpImportScreen(tester, decks: decks, cardCount: 9999);
      await _enterText(
        tester,
        _decksJson([
          {
            'deck': 'New',
            'cards': [card],
          },
        ]),
      );

      expect(find.text('1 card into 1 deck'), findsOneWidget);
      expect(find.textContaining('can sync'), findsNothing);
    });
  });
}
