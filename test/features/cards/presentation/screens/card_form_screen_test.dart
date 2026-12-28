import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:lapse/core/sync/sync_service.dart';
import 'package:lapse/features/cards/data/card_repository_provider.dart';
import 'package:lapse/features/cards/domain/flashcard.dart';
import 'package:lapse/features/cards/presentation/screens/card_form_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';

class _FakeCardRepository extends CardRepository {
  _FakeCardRepository({Map<String, List<Flashcard>>? seedCards})
    : _cardsByDeck = {
        for (final entry in (seedCards ?? <String, List<Flashcard>>{}).entries)
          entry.key: [...entry.value],
      };

  final Map<String, List<Flashcard>> _cardsByDeck;

  int countInDeck(String deckId) => _cardsByDeck[deckId]?.length ?? 0;

  Flashcard cardIn(String deckId) => _cardsByDeck[deckId]!.single;

  /// Tags on other cards.
  List<String> knownTags = [];

  @override
  Future<Flashcard> create(Flashcard card, {Transaction? txn}) async {
    _cardsByDeck.putIfAbsent(card.deckId, () => <Flashcard>[]).add(card);
    return card;
  }

  @override
  Future<bool> frontExistsInDeck({
    required String front,
    required String deckId,
    String? excludeCardId,
  }) async {
    final target = front.trim().toLowerCase();
    return (_cardsByDeck[deckId] ?? <Flashcard>[]).any((card) {
      final sameCard = excludeCardId != null && card.cardId == excludeCardId;
      return !sameCard && card.front.trim().toLowerCase() == target;
    });
  }

  @override
  Future<List<String>> getAllTags() async => knownTags;

  @override
  Future<Flashcard> update(Flashcard card) async => card;

  @override
  Future<void> delete(String cardId) async {}

  @override
  Future<Flashcard?> getById(String cardId) {
    throw UnimplementedError('Unexpected getById call in CardFormScreen tests');
  }

  @override
  Future<List<Flashcard>> getByDeckId(
    String deckId, {
    int? limit,
    int? offset,
    Transaction? txn,
  }) {
    throw UnimplementedError(
      'Unexpected getByDeckId call in CardFormScreen tests',
    );
  }

  @override
  Future<List<Flashcard>> getDueCards(String deckId, {DateTime? asOf}) {
    throw UnimplementedError(
      'Unexpected getDueCards call in CardFormScreen tests',
    );
  }

  @override
  Future<int> countByDeckId(String deckId) {
    throw UnimplementedError(
      'Unexpected countByDeckId call in CardFormScreen tests',
    );
  }

  @override
  Future<int> countDueByDeckId(String deckId) {
    throw UnimplementedError(
      'Unexpected countDueByDeckId call in CardFormScreen tests',
    );
  }

  @override
  Future<Map<DateTime, int>> getDueDateCounts() {
    throw UnimplementedError(
      'Unexpected getDueDateCounts call in CardFormScreen tests',
    );
  }

  @override
  Future<List<Flashcard>> getUnsynced() {
    throw UnimplementedError(
      'Unexpected getUnsynced call in CardFormScreen tests',
    );
  }

  @override
  Future<void> markSynced(Map<String, String> idToUpdatedAt) {
    throw UnimplementedError(
      'Unexpected markSynced call in CardFormScreen tests',
    );
  }
}

class _FakeSyncServiceNotifier extends SyncServiceNotifier {
  @override
  SyncState build() => const SyncState();

  @override
  void schedulePush() {}
}

Finder _frontFieldFinder() => find.byType(TextFormField).first;

Finder _backFieldFinder() => find.byType(TextFormField).at(1);

String _fieldText(WidgetTester tester, Finder finder) {
  final field = tester.widget<TextFormField>(finder);
  return field.controller?.text ?? '';
}

Flashcard _seedCard({
  required String deckId,
  required String front,
  required String back,
}) {
  return Flashcard.newCard(deckId: deckId, front: front, back: back);
}

Future<void> _pumpCardForm(
  WidgetTester tester, {
  required String deckId,
  required CardRepository repo,
}) async {
  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (context, state) => CardFormScreen(deckId: deckId),
      ),
      GoRoute(
        path: '/settings',
        builder: (context, state) => const SizedBox.shrink(),
      ),
    ],
  );

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        cardRepositoryProvider.overrideWith((ref) => repo),
        syncServiceProvider.overrideWith(_FakeSyncServiceNotifier.new),
      ],
      child: MaterialApp.router(routerConfig: router),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _saveAndExpectCleared(
  WidgetTester tester, {
  required _FakeCardRepository repo,
  required String deckId,
  required String front,
  required String back,
  required int sessionCreatedCount,
}) async {
  await tester.enterText(_frontFieldFinder(), front);
  await tester.enterText(_backFieldFinder(), back);
  await tester.tap(find.widgetWithText(OutlinedButton, 'Save & Add Another'));
  // First frame applies form state updates; second frame renders snackbar/count.
  await tester.pump();
  await tester.pump();

  expect(_fieldText(tester, _frontFieldFinder()), isEmpty);
  expect(_fieldText(tester, _backFieldFinder()), isEmpty);
  expect(
    find.text(
      '$sessionCreatedCount card${sessionCreatedCount == 1 ? '' : 's'} added',
    ),
    findsOneWidget,
  );
  expect(repo.countInDeck(deckId), greaterThanOrEqualTo(sessionCreatedCount));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (_) async => null);
  });

  setUp(() => SharedPreferences.setMockInitialValues({}));

  tearDownAll(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
  });

  testWidgets('Save & Add Another clears fields in an empty top-level deck', (
    tester,
  ) async {
    const deckId = 'top-level-empty';
    final repo = _FakeCardRepository();

    await _pumpCardForm(tester, deckId: deckId, repo: repo);

    await _saveAndExpectCleared(
      tester,
      repo: repo,
      deckId: deckId,
      front: 'Top-level question 1',
      back: 'Top-level answer 1',
      sessionCreatedCount: 1,
    );
    await _saveAndExpectCleared(
      tester,
      repo: repo,
      deckId: deckId,
      front: 'Top-level question 2',
      back: 'Top-level answer 2',
      sessionCreatedCount: 2,
    );
  });

  testWidgets('Save & Add Another clears fields in an empty nested deck', (
    tester,
  ) async {
    const deckId = 'nested-empty';
    final repo = _FakeCardRepository();

    await _pumpCardForm(tester, deckId: deckId, repo: repo);

    await _saveAndExpectCleared(
      tester,
      repo: repo,
      deckId: deckId,
      front: 'Nested question 1',
      back: 'Nested answer 1',
      sessionCreatedCount: 1,
    );
    await _saveAndExpectCleared(
      tester,
      repo: repo,
      deckId: deckId,
      front: 'Nested question 2',
      back: 'Nested answer 2',
      sessionCreatedCount: 2,
    );
  });

  testWidgets(
    'Save & Add Another clears fields when nested deck already has cards',
    (tester) async {
      const deckId = 'nested-with-existing';
      final repo = _FakeCardRepository(
        seedCards: {
          deckId: [
            _seedCard(
              deckId: deckId,
              front: 'Existing front',
              back: 'Existing back',
            ),
          ],
        },
      );

      await _pumpCardForm(tester, deckId: deckId, repo: repo);

      await _saveAndExpectCleared(
        tester,
        repo: repo,
        deckId: deckId,
        front: 'Fresh question 1',
        back: 'Fresh answer 1',
        sessionCreatedCount: 1,
      );
      await _saveAndExpectCleared(
        tester,
        repo: repo,
        deckId: deckId,
        front: 'Fresh question 2',
        back: 'Fresh answer 2',
        sessionCreatedCount: 2,
      );
    },
  );

  testWidgets('the preview shows a single line break as a new line', (
    tester,
  ) async {
    await _pumpCardForm(tester, deckId: 'd1', repo: _FakeCardRepository());

    await tester.enterText(_frontFieldFinder(), 'line one\nline two');
    await tester.tap(
      find.descendant(
        of: find.byType(AppBar),
        matching: find.byIcon(Icons.visibility_outlined),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('line one\nline two', findRichText: true), findsOneWidget);
  });

  group('furigana', () {
    Future<Flashcard> createCard(WidgetTester tester, String front) async {
      final repo = _FakeCardRepository();
      await _pumpCardForm(tester, deckId: 'd1', repo: repo);
      await tester.enterText(_frontFieldFinder(), front);
      await tester.enterText(_backFieldFinder(), '御飯（ごはん）');
      await tester.tap(
        find.widgetWithText(OutlinedButton, 'Save & Add Another'),
      );
      await tester.pump();
      await tester.pump();
      return repo.cardIn('d1');
    }

    testWidgets('typed in （ ） is saved in [ ]', (tester) async {
      final card = await createCard(tester, '食（た）べる');

      expect(card.front, '食[た]べる');
      expect(card.back, '御飯[ごはん]');
    });

    testWidgets('is typed in the brackets chosen in Settings', (tester) async {
      SharedPreferences.setMockInitialValues({
        'cards.furigana_brackets': 'corner',
      });
      final card = await createCard(tester, '食「た」べる');

      expect(card.front, '食[た]べる');
      expect(card.back, '御飯（ごはん）');
    });

    testWidgets('shows above its kanji in the preview', (tester) async {
      await _pumpCardForm(tester, deckId: 'd1', repo: _FakeCardRepository());
      await tester.enterText(_frontFieldFinder(), '食（た）べる');
      await tester.tap(find.text('Preview'));
      await tester.pumpAndSettle();

      expect(
        tester.getRect(find.text('た')).bottom,
        lessThanOrEqualTo(tester.getRect(find.text('食')).top),
      );
    });
  });

  group('tags', () {
    final tagsField = find.widgetWithText(TextFormField, 'Tags');

    Future<_FakeCardRepository> openForm(
      WidgetTester tester, {
      List<String> knownTags = const [],
    }) async {
      tester.view.physicalSize = const Size(800, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final repo = _FakeCardRepository()..knownTags = knownTags;
      await _pumpCardForm(tester, deckId: 'd1', repo: repo);
      await tester.enterText(_frontFieldFinder(), 'front');
      await tester.enterText(_backFieldFinder(), 'back');
      return repo;
    }

    testWidgets('a comma or Enter adds one, and typed text counts on saving', (
      tester,
    ) async {
      final repo = await openForm(tester);

      await tester.enterText(tagsField, 'verb,');
      await tester.pump();
      expect(find.widgetWithText(InputChip, 'verb'), findsOneWidget);
      await tester.enterText(tagsField, 'n5');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      expect(find.widgetWithText(InputChip, 'n5'), findsOneWidget);
      await tester.enterText(tagsField, 'food');
      await tester.tap(
        find.widgetWithText(OutlinedButton, 'Save & Add Another'),
      );
      await tester.pump();
      await tester.pump();

      expect(repo.cardIn('d1').tags, ['verb', 'n5', 'food']);
      // The next card starts with the same tags.
      expect(find.byType(InputChip), findsNWidgets(3));
    });

    testWidgets('a word still being converted is not split', (tester) async {
      await openForm(tester);
      await tester.showKeyboard(tagsField);

      tester.testTextInput.updateEditingValue(
        const TextEditingValue(
          text: 'どうし、',
          selection: TextSelection.collapsed(offset: 4),
          composing: TextRange(start: 0, end: 4),
        ),
      );
      await tester.pump();
      expect(find.byType(InputChip), findsNothing);

      tester.testTextInput.updateEditingValue(
        const TextEditingValue(
          text: '動詞、',
          selection: TextSelection.collapsed(offset: 3),
        ),
      );
      await tester.pump();
      expect(find.widgetWithText(InputChip, '動詞'), findsOneWidget);
    });

    testWidgets('tags of other cards can be picked, and set the spelling', (
      tester,
    ) async {
      final repo = await openForm(tester, knownTags: ['N5', 'verb']);

      await tester.tap(find.widgetWithText(ActionChip, 'verb'));
      await tester.pump();
      expect(find.widgetWithText(ActionChip, 'verb'), findsNothing);
      await tester.enterText(tagsField, 'n5,');
      await tester.pump();
      await tester.tap(
        find.widgetWithText(OutlinedButton, 'Save & Add Another'),
      );
      await tester.pump();

      expect(repo.cardIn('d1').tags, ['verb', 'N5']);
    });

    testWidgets('one that is too long is not saved', (tester) async {
      final repo = await openForm(tester);

      await tester.enterText(tagsField, 'a' * 31);
      await tester.tap(find.widgetWithText(ElevatedButton, 'Create'));
      await tester.pump();

      expect(find.textContaining('longer than 30 characters'), findsOneWidget);
      expect(repo.countInDeck('d1'), 0);
    });
  });

  group('at the length limit', () {
    final almostFull = 'あ' * (Flashcard.maxTextLength - 1);
    final converting = TextEditingValue(
      text: '$almostFullにほん',
      selection: TextSelection.collapsed(offset: almostFull.length + 3),
      composing: TextRange(
        start: almostFull.length,
        end: almostFull.length + 3,
      ),
    );

    testWidgets(
      'a word being converted is cut off only once it is confirmed',
      (tester) async {
        await _pumpCardForm(tester, deckId: 'd1', repo: _FakeCardRepository());
        await tester.showKeyboard(_frontFieldFinder());

        tester.testTextInput.updateEditingValue(converting);
        await tester.pump();
        expect(_fieldText(tester, _frontFieldFinder()), '$almostFullにほん');

        tester.testTextInput.updateEditingValue(
          TextEditingValue(
            text: '$almostFull日本',
            selection: TextSelection.collapsed(offset: almostFull.length + 2),
          ),
        );
        await tester.pump();
        expect(_fieldText(tester, _frontFieldFinder()), '$almostFull日');
      },
      variant: const TargetPlatformVariant({
        TargetPlatform.linux,
        TargetPlatform.iOS,
      }),
    );

    testWidgets('text over it is not saved', (tester) async {
      final repo = _FakeCardRepository();
      await _pumpCardForm(tester, deckId: 'd1', repo: repo);
      await tester.enterText(_backFieldFinder(), 'back');
      await tester.showKeyboard(_frontFieldFinder());
      tester.testTextInput.updateEditingValue(converting);
      await tester.pump();

      await tester.tap(find.widgetWithText(ElevatedButton, 'Create'));
      await tester.pump();

      expect(find.text('Front is over 300 characters'), findsOneWidget);
      expect(repo.countInDeck('d1'), 0);
    }, variant: TargetPlatformVariant.only(TargetPlatform.linux));
  });
}
