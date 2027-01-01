import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:lapse/core/sync/sync_service.dart';
import 'package:lapse/core/theme/app_theme.dart';
import 'package:lapse/features/cards/data/card_repository_provider.dart';
import 'package:lapse/features/cards/domain/flashcard.dart';
import 'package:lapse/features/cards/presentation/screens/card_form_screen.dart';
import 'package:lapse/features/cards/presentation/widgets/added_cards.dart';
import 'package:lapse/features/cards/presentation/widgets/card_side_field.dart';
import 'package:lapse/features/cards/presentation/widgets/card_type_button.dart';
import 'package:lapse/features/study/presentation/widgets/card_side.dart';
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
  bool failsToSave = false;

  @override
  Future<Flashcard> create(Flashcard card, {Transaction? txn}) async {
    if (failsToSave) throw StateError('disk full');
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
  Future<List<Flashcard>> getDueCards(
    List<String> deckIds, {
    required int newCards,
    DateTime? asOf,
  }) {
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
  Flashcard? card,
}) async {
  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (context, state) => CardFormScreen(deckId: deckId, card: card),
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
      child: MaterialApp.router(theme: AppTheme.dark, routerConfig: router),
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

  testWidgets('a side is formatted once you leave it, with a single line break '
      'as a new line', (tester) async {
    await _pumpCardForm(tester, deckId: 'd1', repo: _FakeCardRepository());

    await tester.enterText(_frontFieldFinder(), '**line one**\nline two');
    await tester.pump();
    final formatted = find.text('line one\nline two', findRichText: true);
    expect(formatted, findsNothing);

    await tester.tap(_backFieldFinder());
    await tester.pumpAndSettle();
    expect(formatted, findsOneWidget);

    await tester.tap(_frontFieldFinder());
    await tester.pumpAndSettle();
    expect(formatted, findsNothing);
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

    testWidgets('shows above its kanji once you leave the side', (
      tester,
    ) async {
      await _pumpCardForm(tester, deckId: 'd1', repo: _FakeCardRepository());
      await tester.enterText(_frontFieldFinder(), '食（た）べる');
      await tester.tap(_backFieldFinder());
      await tester.pumpAndSettle();

      expect(
        tester.getRect(find.text('た')).bottom,
        lessThanOrEqualTo(tester.getRect(find.text('食')).top),
      );
    });
  });

  group('tags', () {
    final tagsField = find.byType(TextFormField).at(2);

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

      await tester.enterText(tagsField, 'a' * 61);
      await tester.tap(find.text('Create'));
      await tester.pump();

      expect(find.textContaining('longer than 60 characters'), findsOneWidget);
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

      await tester.tap(find.text('Create'));
      await tester.pump();

      expect(find.text('Front is over 300 characters'), findsOneWidget);
      expect(repo.countInDeck('d1'), 0);
    }, variant: TargetPlatformVariant.only(TargetPlatform.linux));
  });

  Finder side(String name) => find.byWidgetPredicate(
    (widget) => widget is CardSideField && widget.name == name,
  );

  /// Shows the editor in a window of [size], of which an open [keyboard] covers
  /// the lowest part.
  Future<_FakeCardRepository> openAt(
    WidgetTester tester,
    Size size, {
    double keyboard = 0,
    double textScale = 1,
    Flashcard? card,
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1
      ..viewInsets = FakeViewPadding(bottom: keyboard);
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    final repo = _FakeCardRepository()..knownTags = ['n5', 'verb', 'noun'];
    await _pumpCardForm(tester, deckId: 'd1', repo: repo, card: card);
    return repo;
  }

  group('the two sides', () {
    testWidgets('are next to each other where there is room', (tester) async {
      await openAt(tester, const Size(1320, 788));
      final front = tester.getRect(side('Front'));
      expect(tester.getRect(side('Back')).top, front.top);
      expect(
        front.size.aspectRatio,
        moreOrLessEquals(CardSide.largestSize.aspectRatio),
      );

      await openAt(tester, const Size(700, 788));
      final above = tester.getRect(side('Front'));
      final below = tester.getRect(side('Back'));
      expect(below.top, greaterThan(above.bottom));
      expect(below.height, moreOrLessEquals(above.height));
    });

    testWidgets('fold on phones, except for the one being written', (
      tester,
    ) async {
      double height(String name) => tester.getSize(side(name)).height;

      await openAt(tester, const Size(390, 823), keyboard: 300);
      expect(height('Back'), CardSideField.foldedHeight);
      expect(height('Front'), greaterThan(150));

      await tester.tap(find.text('Write the answer'));
      await tester.pumpAndSettle();
      expect(height('Front'), CardSideField.foldedHeight);
      expect(height('Back'), greaterThan(150));
      tester.testTextInput.enterText('to eat');
      await tester.pump();
      expect(_fieldText(tester, find.byType(TextFormField).first), 'to eat');

      // Without the keyboard, there's room for both.
      tester.view.viewInsets = FakeViewPadding.zero;
      await tester.pumpAndSettle();
      expect(height('Front'), moreOrLessEquals(height('Back')));
    });

    testWidgets('say what is missing until it is there', (tester) async {
      final repo = await openAt(tester, const Size(1320, 788));
      await tester.enterText(_backFieldFinder(), 'back');
      await tester.pump();
      expect(find.text('Front is required'), findsNothing);

      await tester.tap(find.text('Create'));
      await tester.pumpAndSettle();
      expect(find.text('Front is required'), findsOneWidget);
      expect(find.text('Back is required'), findsNothing);
      expect(repo.countInDeck('d1'), 0);

      // It's ready to be written in.
      tester.testTextInput.enterText('front');
      await tester.pump();
      expect(find.text('Front is required'), findsNothing);
      expect(_fieldText(tester, _frontFieldFinder()), 'front');
    });

    testWidgets('count the characters near the limit', (tester) async {
      await openAt(tester, const Size(1320, 788));
      await tester.enterText(_frontFieldFinder(), 'a' * 239);
      await tester.pump();
      expect(find.textContaining('left'), findsNothing);

      await tester.enterText(_frontFieldFinder(), 'a' * 288);
      await tester.pump();
      expect(find.text('12 left'), findsOneWidget);
    });
  });

  group('while a keyboard is open', () {
    // An iPhone SE with the Japanese keyboard, a small Android phone, and two
    // usual ones.
    for (final (size, keyboard, hasTags) in const [
      (Size(375, 667), 304.0, false),
      (Size(360, 640), 260.0, false),
      (Size(390, 823), 300.0, true),
      (Size(412, 915), 340.0, true),
    ]) {
      testWidgets('everything needed fits above it at $size', (tester) async {
        await openAt(tester, size, keyboard: keyboard);
        for (final needed in [
          find.byTooltip('Bold'),
          find.byTooltip('Furigana'),
          find.text('Save & Add Another'),
          find.text('Create'),
        ]) {
          expect(
            tester.getRect(needed).bottom,
            lessThan(size.height - keyboard),
          );
          expect(needed.hitTestable(), findsOneWidget);
        }
        expect(find.text('Add a tag'), hasTags ? findsOneWidget : findsNothing);

        // Tapping elsewhere closes it, and there's room for the tags again.
        await tester.tap(find.text('New Card'));
        tester.view.viewInsets = FakeViewPadding.zero;
        await tester.pumpAndSettle();
        expect(find.text('Add a tag'), findsOneWidget);
        expect(find.text('Write the question'), findsOneWidget);
      });
    }
  });

  for (final (size, keyboard) in const [
    (Size(320, 480), 216.0),
    (Size(400, 464), 0.0),
    (Size(844, 390), 200.0),
    (Size(1000, 500), 0.0),
  ]) {
    for (final textScale in [1.0, 2.0]) {
      testWidgets('nothing overflows at $size with text size $textScale', (
        tester,
      ) async {
        await openAt(tester, size, keyboard: keyboard, textScale: textScale);
        await tester.tap(find.text('Create', skipOffstage: false));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      });
    }
  }

  group('the format buttons', () {
    testWidgets('change the side that was written in last', (tester) async {
      await openAt(tester, const Size(1320, 788));
      await tester.enterText(_frontFieldFinder(), 'one');
      await tester.enterText(_backFieldFinder(), 'two');
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Bold'));
      await tester.pump();
      expect(_fieldText(tester, _backFieldFinder()), 'two****');
      // The cursor is between the marks.
      tester.testTextInput.enterText('two**three**');
      await tester.pump();

      // Also after leaving it.
      await tester.tapAt(const Offset(660, 600));
      await tester.pumpAndSettle();
      expect(find.text('twothree', findRichText: true), findsOneWidget);
      await tester.tap(find.byTooltip('List'));
      await tester.pump();
      expect(_fieldText(tester, _frontFieldFinder()), 'one');
      expect(_fieldText(tester, _backFieldFinder()), '- two**three**');
    });

    testWidgets('type furigana in the brackets chosen in Settings', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({
        'cards.furigana_brackets': 'corner',
      });
      await openAt(tester, const Size(1320, 788));
      await tester.enterText(_frontFieldFinder(), '食');
      await tester.tap(find.byTooltip('Furigana'));
      await tester.pump();
      expect(_fieldText(tester, _frontFieldFinder()), '食「」');
    });
  });

  testWidgets('only basic cards can be picked', (tester) async {
    await openAt(tester, const Size(390, 823));
    await tester.tap(find.byType(CardTypeButton));
    await tester.pumpAndSettle();
    expect(find.text('Later'), findsNWidgets(3));

    await tester.tap(find.text('Cloze'));
    await tester.pumpAndSettle();
    expect(find.text('Cloze'), findsOneWidget, reason: 'still open');
    await tester.tap(find.text('Basic'));
    await tester.pumpAndSettle();
    expect(find.text('Cloze'), findsNothing);
  });

  testWidgets('an existing card is saved or deleted, never added', (
    tester,
  ) async {
    await openAt(
      tester,
      const Size(1320, 788),
      card: _seedCard(deckId: 'd1', front: 'one', back: '**two**'),
    );
    expect(find.text('Edit Card'), findsOneWidget);
    expect(find.text('Save'), findsOneWidget);
    expect(find.text('Save & Add Another'), findsNothing);
    expect(find.byTooltip('Delete card'), findsOneWidget);
    expect(find.text('two', findRichText: true), findsOneWidget);
  });

  testWidgets('a card that fails to save stays, and says so', (tester) async {
    final repo = await openAt(tester, const Size(1320, 788));
    repo.failsToSave = true;
    await tester.enterText(_frontFieldFinder(), 'front');
    await tester.enterText(_backFieldFinder(), 'back');
    await tester.tap(find.text('Save & Add Another'));
    for (var i = 0; i < 3; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(find.textContaining('Failed to save the card'), findsOneWidget);
    expect(_fieldText(tester, _frontFieldFinder()), 'front');

    // The toast has to finish.
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 1));
  });

  group('an added card', () {
    Future<_FakeCardRepository> add(WidgetTester tester) async {
      final repo = await openAt(tester, const Size(1320, 788));
      await tester.enterText(_frontFieldFinder(), 'front');
      await tester.enterText(_backFieldFinder(), 'back');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save & Add Another'));
      // A second press before the card is cleared changes nothing.
      await tester.tap(find.text('Save & Add Another'));
      await tester.pump();
      await tester.pump();
      return repo;
    }

    testWidgets('flies to the count while the next one can be written', (
      tester,
    ) async {
      final repo = await add(tester);
      expect(repo.countInDeck('d1'), 1);
      expect(find.text('1 card added'), findsOneWidget);
      final picture = find.byType(RawImage);
      final start = tester.getRect(picture);
      tester.testTextInput.enterText('next');
      await tester.pump(const Duration(milliseconds: 200));
      expect(_fieldText(tester, _frontFieldFinder()), 'next');

      final later = tester.getRect(picture);
      expect(later.width, lessThan(start.width));
      final stack = tester.getCenter(find.byType(AddedCardsCount));
      expect(
        (later.center - stack).distance,
        lessThan((start.center - stack).distance),
      );
      await tester.pumpAndSettle();
      expect(picture, findsNothing);
    });

    testWidgets('only counts with reduced motion', (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(reduceMotion: true);
      await add(tester);
      expect(find.text('1 card added'), findsOneWidget);
      expect(find.byType(RawImage), findsNothing);
    });
  });
}
