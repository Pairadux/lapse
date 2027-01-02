import 'dart:async';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:lapse/core/routing/route_observer.dart';
import 'package:lapse/core/routing/routes.dart';
import 'package:lapse/core/sync/sync_attention_provider.dart';
import 'package:lapse/core/sync/sync_service.dart';
import 'package:lapse/core/theme/app_colors.dart';
import 'package:lapse/core/theme/app_theme.dart';
import 'package:lapse/core/utils/study_day.dart';
import 'package:lapse/core/widgets/deck_picker_dialog.dart';
import 'package:lapse/core/widgets/sliver_bar_extension.dart';
import 'package:lapse/core/widgets/speed_dial_fab.dart';
import 'package:lapse/features/cards/data/card_repository_provider.dart';
import 'package:lapse/features/cards/domain/flashcard.dart';
import 'package:lapse/features/cards/presentation/widgets/card_table.dart';
import 'package:lapse/features/decks/data/deck_repository_provider.dart';
import 'package:lapse/features/decks/domain/deck.dart';
import 'package:lapse/features/decks/domain/deck_with_counts.dart';
import 'package:lapse/features/decks/presentation/providers/deck_detail_provider.dart';
import 'package:lapse/features/decks/presentation/screens/deck_detail_screen.dart';
import 'package:lapse/features/decks/presentation/screens/deck_list_screen.dart';
import 'package:lapse/features/decks/presentation/widgets/deck_card.dart';
import 'package:lapse/features/decks/presentation/widgets/due_badge.dart';
import 'package:lapse/features/decks/presentation/widgets/today_strip.dart';
import 'package:lapse/features/study/data/review_repository_provider.dart';
import 'package:lapse/features/study/presentation/providers/new_card_limit_provider.dart';
import 'package:lapse/features/tutorial/presentation/widgets/tour_offer.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';

import '../../../../support/phone_view.dart';

final _deck = Deck.create(deckName: 'Spanish');
final _child = Deck.create(deckName: 'Verbs', parentId: _deck.deckId);

/// One deck with a sub-deck. Its [due] count changes as time passes, and
/// [unstarted] cards were never studied.
class _FakeDeckRepository extends DeckRepository {
  Deck deck = _deck;
  final List<Deck> created = [];

  /// Whether nobody has made a deck yet.
  bool isEmpty = false;
  int due = 0;
  int cards = 3;
  int unstarted = 0;

  /// When set, counting waits for it.
  Completer<void>? holdCounts;

  final List<String> deleted = [];

  @override
  Future<void> delete(String deckId) async => deleted.add(deckId);

  @override
  Future<bool> nameExistsAtLevel({
    required String name,
    String? parentId,
    String? excludeDeckId,
  }) async => false;

  @override
  Future<Deck> create(Deck deck, {Transaction? txn}) async {
    created.add(deck);
    return deck;
  }

  @override
  Future<bool> rename(String deckId, String name) async {
    deck = deck.copyWith(deckName: name);
    return true;
  }

  @override
  Future<Deck?> getById(String deckId) async {
    if (deleted.contains(deckId)) return null;
    return deckId == _child.deckId ? _child : deck;
  }

  @override
  Future<List<Deck>> getAll() async => isEmpty ? [] : [_deck, _child];

  @override
  Future<List<Deck>> getAncestors(String deckId) async => [
    if (deckId == _child.deckId) _deck,
  ];

  @override
  Future<List<String>> getDescendantIds(String? deckId) async => [
    if (deckId == null || deckId == _deck.deckId) _deck.deckId,
    _child.deckId,
  ];

  @override
  Future<List<DeckWithCounts>> getDecksWithCounts({String? parentId}) async => [
    if (parentId == null && !isEmpty && !deleted.contains(_deck.deckId))
      DeckWithCounts(
        deck: deck,
        cardCount: cards,
        dueCount: due,
        newCount: unstarted,
      ),
    if (parentId == _deck.deckId && !deleted.contains(_child.deckId))
      DeckWithCounts(deck: _child, cardCount: 0, dueCount: 0, newCount: 0),
    for (final deck in created)
      if (deck.parentId == parentId)
        DeckWithCounts(deck: deck, cardCount: 0, dueCount: 0, newCount: 0),
  ];

  @override
  Future<({int cardCount, int dueCount, int newCount})> getAggregatedCounts(
    String? deckId,
  ) async {
    await holdCounts?.future;
    return (cardCount: cards, dueCount: due, newCount: unstarted);
  }
}

class _FakeCardRepository extends CardRepository {
  _FakeCardRepository(int count)
    : _cards = [
        for (var i = 0; i < count; i++)
          Flashcard.newCard(deckId: _deck.deckId, front: 'card $i', back: 'b'),
      ];

  final List<Flashcard> _cards;
  final _inChild = Flashcard.newCard(
    deckId: _child.deckId,
    front: '食[た]べる',
    back: 'Eat',
  );
  final List<String> deleted = [];
  bool failToMove = false;

  List<String> frontsIn(Deck deck) => [
    for (final card in _cards)
      if (card.deckId == deck.deckId) card.front,
  ];

  @override
  Future<void> deleteAll(Iterable<String> cardIds) async =>
      deleted.addAll(cardIds);

  @override
  Future<int> moveAll(Iterable<String> cardIds, String deckId) async {
    if (failToMove) throw StateError('disk full');
    final moving = {
      for (final card in [..._cards, _inChild])
        if (cardIds.contains(card.cardId) && card.deckId != deckId) card.cardId,
    };
    for (var i = 0; i < _cards.length; i++) {
      if (moving.contains(_cards[i].cardId)) {
        _cards[i] = _cards[i].copyWith(deckId: deckId);
      }
    }
    return moving.length;
  }

  @override
  Future<List<Flashcard>> getByDeckIds(List<String> deckIds) async => [
    for (final card in [..._cards, _inChild])
      if (deckIds.contains(card.deckId) && !deleted.contains(card.cardId)) card,
  ];

  /// How many cards are due, by how many days away.
  Map<int, int> dueInDays = {};

  @override
  Future<Map<DateTime, int>> getDueDateCounts() async {
    final today = StudyDay.of(DateTime.now());
    return {
      for (final MapEntry(key: days, value: count) in dueInDays.entries)
        DateTime(today.year, today.month, today.day + days): count,
    };
  }

  /// When set, loading a further page waits for it.
  Completer<void>? holdNextPage;

  @override
  Future<List<Flashcard>> getByDeckId(
    String deckId, {
    int? limit,
    int? offset,
    Transaction? txn,
  }) async {
    if (offset != null && offset > 0) await holdNextPage?.future;
    return _cards
        .where(
          (card) => card.deckId == deckId && !deleted.contains(card.cardId),
        )
        .skip(offset ?? 0)
        .take(limit ?? _cards.length)
        .toList();
  }
}

class _FakeReviewRepository extends ReviewRepository {
  int startedToday = 0;
  int reviewsToday = 0;

  @override
  Future<Map<DateTime, int>> countByStudyDay() async => {
    if (reviewsToday > 0) StudyDay.of(DateTime.now()): reviewsToday,
  };

  @override
  Future<int> countNewCardsStarted({required DateTime since}) async =>
      startedToday;
}

class _FakeSyncServiceNotifier extends SyncServiceNotifier {
  int pushes = 0;

  @override
  SyncState build() => const SyncState();

  @override
  void schedulePush() => pushes++;

  void finishSync() => state = state.copyWith(lastSyncTime: DateTime.now());
}

class _Harness {
  _Harness(this.decks, this.cards, this.reviews, this.container);

  final _FakeDeckRepository decks;
  final _FakeCardRepository cards;
  final _FakeReviewRepository reviews;
  final ProviderContainer container;

  int get loadedCards => container
      .read(deckDetailProvider(_deck.deckId))
      .requireValue
      .cards
      .length;

  _FakeSyncServiceNotifier get _sync =>
      container.read(syncServiceProvider.notifier) as _FakeSyncServiceNotifier;
  int get pushes => _sync.pushes;
  void finishSync() => _sync.finishSync();
}

Future<_Harness> _pumpDeckList(
  WidgetTester tester, {
  int cards = 3,
  int unstarted = 0,
  bool isEmpty = false,
  String? syncProblem,
}) async {
  SharedPreferences.setMockInitialValues({});
  final deckRepo = _FakeDeckRepository()
    ..cards = cards
    ..unstarted = unstarted
    ..isEmpty = isEmpty;
  final reviewRepo = _FakeReviewRepository();
  final cardRepo = _FakeCardRepository(cards);
  final container = ProviderContainer(
    overrides: [
      deckRepositoryProvider.overrideWithValue(deckRepo),
      cardRepositoryProvider.overrideWithValue(cardRepo),
      reviewRepositoryProvider.overrideWithValue(reviewRepo),
      syncServiceProvider.overrideWith(_FakeSyncServiceNotifier.new),
      syncAttentionProvider.overrideWithValue(syncProblem),
    ],
  );
  addTearDown(container.dispose);
  final router = GoRouter(
    observers: [routeObserver],
    routes: [
      GoRoute(path: Routes.home, builder: (_, _) => const DeckListScreen()),
      GoRoute(
        path: Routes.deck,
        builder: (_, state) =>
            DeckDetailScreen(deckId: state.pathParameters['deckId']!),
      ),
      GoRoute(
        path: Routes.study,
        builder: (_, state) {
          final newCards = (state.extra! as Map)['newCards'];
          return Scaffold(body: Text('Studying, new cards: $newCards'));
        },
      ),
      GoRoute(
        path: Routes.studyAll,
        builder: (_, state) {
          final extra = state.extra! as Map;
          return Scaffold(
            body: Text(
              'Studying ${extra['name']}, ${(extra['deckIds'] as List).length} '
              'decks, new cards: ${extra['newCards']}',
            ),
          );
        },
      ),
      GoRoute(
        path: Routes.card,
        builder: (_, state) => Scaffold(
          body: Text('Editing in ${state.pathParameters['deckId']}'),
        ),
      ),
      GoRoute(
        path: Routes.settings,
        builder: (_, _) => const Scaffold(body: Text('Settings')),
      ),
      GoRoute(
        path: Routes.tutorial,
        builder: (_, _) => const Scaffold(body: Text('The tutorial')),
      ),
    ],
  );
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(theme: AppTheme.dark, routerConfig: router),
    ),
  );
  await tester.pumpAndSettle();
  return _Harness(deckRepo, cardRepo, reviewRepo, container);
}

Future<void> _openDeck(WidgetTester tester) async {
  await tester.tap(find.text('Spanish'));
  await tester.pumpAndSettle();
  expect(find.byType(DeckDetailScreen), findsOneWidget);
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

/// Scrolls down until the second page of 50 cards has been asked for.
Future<void> _scrollToSecondPage(WidgetTester tester) async {
  await tester.drag(find.byType(CustomScrollView), const Offset(0, -20000));
  await tester.pump();
}

void main() {
  group('the tour on desktop', () {
    testWidgets('is offered to someone without decks', (tester) async {
      await _pumpDeckList(tester, isEmpty: true);

      await tester.tap(find.text('Take the tour'));
      await tester.pumpAndSettle();

      expect(find.text('The tutorial'), findsOneWidget);
    });

    testWidgets('stays away once turned down', (tester) async {
      await _pumpDeckList(tester, isEmpty: true);

      await tester.tap(find.text('No thanks'));
      await tester.pumpAndSettle();

      expect(find.byType(TourOffer), findsNothing);
      expect(find.text('Create Deck'), findsOneWidget);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool('tutorial.closed'), isTrue);
    });

    testWidgets('is not offered to someone with decks', (tester) async {
      await _pumpDeckList(tester);
      expect(find.byType(TourOffer), findsNothing);
    });

    testWidgets('fits the smallest window', (tester) async {
      tester.view
        ..physicalSize = const Size(400, 460)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await _pumpDeckList(tester, isEmpty: true);

      expect(
        tester
            .getRect(find.byType(TourOffer))
            .overlaps(tester.getRect(find.byType(FloatingActionButton))),
        isFalse,
      );
    });
  });

  testWidgets('a deck is counted again each time it is opened', (tester) async {
    final h = await _pumpDeckList(tester);
    await _openDeck(tester);
    expect(find.textContaining('0 due'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    h.decks.due = 2;
    await _openDeck(tester);

    expect(find.textContaining('2 due'), findsOneWidget);
  });

  testWidgets('a new deck appears where it was created', (tester) async {
    await _pumpDeckList(tester);
    await tester.tap(find.byIcon(Icons.add));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'French');
    await tester.tap(find.text('Create'));
    await tester.pumpAndSettle();
    expect(find.text('French'), findsOneWidget);

    await _openDeck(tester);
    expect(find.text('French'), findsNothing);
    await tester.tap(find.byIcon(Icons.add));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.folder_outlined));
    await tester.pumpAndSettle();
    expect(find.text('New deck in Spanish'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Nouns');
    await tester.tap(find.text('Create'));
    await tester.pumpAndSettle();
    expect(find.text('Nouns'), findsOneWidget);
  });

  testWidgets('a renamed deck has its new name on its page and on home', (
    tester,
  ) async {
    await _pumpDeckList(tester);
    await _openDeck(tester);
    await tester.tap(find.byIcon(Icons.edit_outlined));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Español');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AppBar, 'Español'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Español'), findsOneWidget);

    await tester.longPress(find.text('Español'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Rename'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Castellano');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Castellano'), findsOneWidget);
  });

  testWidgets('home warns about a sync problem and leads to Settings', (
    tester,
  ) async {
    await _pumpDeckList(tester, syncProblem: 'Sync keeps failing');

    await tester.tap(find.byTooltip('Sync keeps failing'));
    await tester.pumpAndSettle();
    expect(find.text('Settings'), findsOneWidget);
  });

  group("today looks like part of a phone's top bar", () {
    Rect background(WidgetTester tester) => tester.getRect(
      find
          .descendant(
            of: find.byType(SliverBarExtension),
            matching: find.byType(ColoredBox),
          )
          .first,
    );

    testWidgets('with the bar keeping its color as the decks scroll', (
      tester,
    ) async {
      usePhoneView(tester, size: const Size(390, 300));
      await _pumpDeckList(tester);
      Material bar() => tester.widget<Material>(
        find
            .descendant(
              of: find.byType(AppBar),
              matching: find.byType(Material),
            )
            .first,
      );
      final color = bar().color;
      expect(color, AppColors.surface);

      await tester.drag(find.byType(CustomScrollView), const Offset(0, -100));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(find.byType(TodayStrip)).dy, lessThan(0));
      expect((bar().color, bar().elevation), (color, 0));
    });

    testWidgets('without a gap, however far the list is pulled down', (
      tester,
    ) async {
      usePhoneView(tester);
      await _pumpDeckList(tester);
      final barBottom = tester.getBottomLeft(find.byType(AppBar)).dy;
      final strip = tester.getSize(find.byType(TodayStrip));
      expect(
        background(tester),
        Rect.fromLTWH(0, barBottom, 390, strip.height),
      );

      final finger = await tester.startGesture(const Offset(200, 400));
      for (var i = 0; i < 10; i++) {
        await finger.moveBy(const Offset(0, 60));
        await tester.pump();
        final top = tester.getTopLeft(find.byType(TodayStrip)).dy;
        expect(top, greaterThan(barBottom));
        expect(background(tester).top, moreOrLessEquals(barBottom));
        expect(background(tester).bottom, top + strip.height);
      }
      await finger.up();
      await tester.pumpAndSettle();
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
  });

  testWidgets('home shows no sync icon while sync is fine', (tester) async {
    await _pumpDeckList(tester);
    expect(find.byIcon(Icons.cloud_off_outlined), findsNothing);
  });

  testWidgets('coming back to the app refreshes the deck list', (tester) async {
    final h = await _pumpDeckList(tester);
    expect(find.textContaining('2 due'), findsNothing);

    h.decks.due = 2;
    await _leaveAndReturn(tester);

    expect(find.text('2 cards are fading'), findsOneWidget);
    expect(find.text('2 due'), findsOneWidget, reason: 'the deck');
  });

  testWidgets('coming back to the app refreshes the open deck', (tester) async {
    final h = await _pumpDeckList(tester);
    await _openDeck(tester);

    h.decks.due = 2;
    await _leaveAndReturn(tester);

    expect(find.textContaining('2 due'), findsOneWidget);
  });

  testWidgets('Study goes by what is due now, not by the page', (tester) async {
    final h = await _pumpDeckList(tester);
    await _openDeck(tester);

    await tester.tap(find.text('Study'));
    await tester.pumpAndSettle();
    expect(find.text('All caught up!'), findsOneWidget);
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();

    h.decks.due = 1;
    await tester.tap(find.text('Study'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Studying'), findsOneWidget);
  });

  group('studying from the home screen', () {
    testWidgets('covers every deck', (tester) async {
      final h = await _pumpDeckList(tester);
      h.decks.due = 4;
      await _leaveAndReturn(tester);

      await tester.tap(find.text('Study'));
      await tester.pumpAndSettle();

      expect(
        find.text('Studying All decks, 2 decks, new cards: null'),
        findsOneWidget,
      );
    });

    testWidgets('offers more new cards once caught up', (tester) async {
      final h = await _pumpDeckList(tester, unstarted: 300);
      expect(find.text('20 new cards to learn'), findsOneWidget);

      h.reviews
        ..startedToday = 20
        ..reviewsToday = 25;
      h.cards.dueInDays = {1: 5, 9: 2};
      await _leaveAndReturn(tester);
      expect(find.text("You're done for today"), findsOneWidget);
      expect(find.text('5 cards come back tomorrow'), findsOneWidget);
      expect(find.text('Study'), findsNothing);

      await tester.tap(find.text('Study 20 more new cards'));
      await tester.pumpAndSettle();
      expect(find.textContaining('new cards: 20'), findsOneWidget);
    });

    testWidgets('counts again on the way back', (tester) async {
      final h = await _pumpDeckList(tester);
      h.decks.due = 4;
      await _leaveAndReturn(tester);
      await tester.tap(find.text('Study'));
      await tester.pumpAndSettle();

      h.decks.due = 1;
      h.reviews.reviewsToday = 3;
      tester.state<NavigatorState>(find.byType(Navigator).first).pop();
      await tester.pumpAndSettle();

      expect(find.text('1 card is fading'), findsOneWidget);
      expect(find.text('3'), findsOneWidget, reason: 'reviews today');
    });
  });

  group('new cards', () {
    testWidgets('show up to the daily limit, minus those started today', (
      tester,
    ) async {
      final h = await _pumpDeckList(tester, unstarted: 300);
      expect(find.widgetWithText(DueBadge, '20 new'), findsOneWidget);

      h.decks.due = 5;
      h.reviews.startedToday = 12;
      await _leaveAndReturn(tester);
      expect(find.text('5 due · 8 new'), findsOneWidget);

      await _openDeck(tester);
      expect(find.textContaining('5 due  ·  8 new'), findsOneWidget);
      await tester.tap(find.text('Study'));
      await tester.pumpAndSettle();
      expect(find.text('Studying, new cards: null'), findsOneWidget);
    });

    testWidgets('follow a changed limit at once', (tester) async {
      final h = await _pumpDeckList(tester, unstarted: 300);

      await h.container.read(newCardLimitProvider.notifier).choose(50);
      await tester.pumpAndSettle();

      expect(find.widgetWithText(DueBadge, '50 new'), findsOneWidget);
      expect(find.text('50 new cards to learn'), findsOneWidget);
    });

    testWidgets('past the limit are offered once caught up', (tester) async {
      final h = await _pumpDeckList(tester, unstarted: 300);
      h.reviews.startedToday = 20;
      await _openDeck(tester);
      expect(find.textContaining('new'), findsNothing);

      await tester.tap(find.text('Study'));
      await tester.pumpAndSettle();
      expect(find.textContaining('300 new cards left'), findsOneWidget);
      await tester.tap(find.text('Study 20 more'));
      await tester.pumpAndSettle();

      expect(find.text('Studying, new cards: 20'), findsOneWidget);
    });

    testWidgets('are not offered when there are none', (tester) async {
      await _pumpDeckList(tester);
      await _openDeck(tester);

      await tester.tap(find.text('Study'));
      await tester.pumpAndSettle();

      expect(find.text('All caught up!'), findsOneWidget);
      expect(find.textContaining('more'), findsNothing);
    });

    testWidgets('can be offered with a limit of none', (tester) async {
      final h = await _pumpDeckList(tester, unstarted: 7);
      await h.container.read(newCardLimitProvider.notifier).choose(0);
      await tester.pumpAndSettle();
      expect(find.byType(DueBadge), findsNothing);
      expect(find.text('Study 7 more new cards'), findsOneWidget);

      await _openDeck(tester);
      await tester.tap(find.text('Study'));
      await tester.pumpAndSettle();

      expect(find.text('Study 7 more'), findsOneWidget);
    });
  });

  testWidgets('cards are listed as a table, in search results too', (
    tester,
  ) async {
    await _pumpDeckList(tester);
    await _openDeck(tester);
    for (final column in ['Front', 'Back', 'Due']) {
      expect(find.text(column), findsOneWidget);
    }
    expect(find.text('New'), findsNWidgets(3));

    await tester.tap(find.byTooltip('Search cards'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'card 1');
    await tester.pumpAndSettle();
    expect(find.text('Back'), findsOneWidget);
    expect(find.text('New'), findsOneWidget);
  });

  testWidgets('the header stays while the cards scroll', (tester) async {
    await _pumpDeckList(tester, cards: 120);
    await _openDeck(tester);

    await _scrollToSecondPage(tester);
    await tester.pumpAndSettle();

    expect(find.text('card 0'), findsNothing);
    expect(find.text('Study').hitTestable(), findsOneWidget);
    expect(find.text('Home').hitTestable(), findsOneWidget);
  });

  group('searching a deck', () {
    Future<void> search(WidgetTester tester, String text) async {
      await tester.tap(find.byTooltip('Search cards'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), text);
      await tester.pumpAndSettle();
    }

    testWidgets('finds cards that are not loaded yet', (tester) async {
      await _pumpDeckList(tester, cards: 120);
      await _openDeck(tester);

      await search(tester, 'CARD 117');

      expect(find.textContaining('card 117'), findsOneWidget);
      expect(find.text('card 1'), findsNothing);
      expect(find.text('Verbs'), findsNothing, reason: 'cards only');
      expect(find.text('Study'), findsOneWidget);
    });

    testWidgets('finds cards in sub-decks and opens them there', (
      tester,
    ) async {
      await _pumpDeckList(tester);
      await _openDeck(tester);

      await search(tester, '食べ');
      await tester.tap(find.textContaining('食べる'));
      await tester.pumpAndSettle();

      expect(find.text('Editing in ${_child.deckId}'), findsOneWidget);
    });

    testWidgets('clearing or closing it brings back the deck', (tester) async {
      await _pumpDeckList(tester);
      await _openDeck(tester);
      await search(tester, 'nothing like this');
      expect(find.text('No matching cards'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.clear));
      await tester.pumpAndSettle();
      expect(find.text('Verbs'), findsOneWidget);
      expect(find.byType(TextField), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'card 1');
      await tester.pumpAndSettle();
      expect(find.textContaining('card 0'), findsNothing);
      await tester.tap(find.byTooltip('Close search'));
      await tester.pumpAndSettle();
      expect(find.byType(TextField), findsNothing);
      expect(find.textContaining('card 0'), findsOneWidget);
    });

    testWidgets('a deleted card leaves the results', (tester) async {
      final h = await _pumpDeckList(tester);
      await _openDeck(tester);
      await search(tester, 'card');
      expect(find.textContaining('card 1'), findsOneWidget);

      await tester.longPress(find.textContaining('card 1'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, 'Delete'));
      await tester.pumpAndSettle();

      expect(h.cards.deleted, hasLength(1));
      expect(find.textContaining('card 1'), findsNothing);
      expect(find.textContaining('card 2'), findsOneWidget);
    });
  });

  group('selecting cards', () {
    // Not the search field, which can hold the same text.
    Finder card(int number) => find.descendant(
      of: find.byType(CardTableRow),
      matching: find.text('card $number'),
    );

    Future<void> tap(WidgetTester tester, Finder finder) async {
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    Future<void> startWith(WidgetTester tester, Finder finder) async {
      await tester.longPress(finder);
      await tester.pumpAndSettle();
      await tap(tester, find.text('Select'));
    }

    /// Picks [deck] in the dialog that asks where to move cards.
    Future<void> moveTo(WidgetTester tester, Deck deck) async {
      await tap(tester, find.byTooltip('Move'));
      await tap(
        tester,
        find.descendant(
          of: find.byType(DeckPickerDialog),
          matching: find.text(deck.deckName),
        ),
      );
      await tap(tester, find.widgetWithText(FilledButton, 'Move'));
    }

    /// Lets toasts close, so the next test can show one.
    Future<void> settleToasts(WidgetTester tester) async {
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 1));
    }

    testWidgets('deletes the ticked ones after asking once', (tester) async {
      final h = await _pumpDeckList(tester);
      await _openDeck(tester);

      await startWith(tester, card(0));
      expect(find.text('1 selected'), findsOneWidget);
      await tap(tester, card(1));
      await tap(tester, card(2));
      await tap(tester, card(1));
      expect(find.text('2 selected'), findsOneWidget);
      expect(find.byIcon(Icons.check_circle), findsNWidgets(2));

      await tap(tester, find.byTooltip('Delete'));
      expect(find.text('Delete 2 cards?'), findsOneWidget);
      await tap(tester, find.text('Cancel'));
      expect(find.text('2 selected'), findsOneWidget, reason: 'still ticked');
      expect(h.cards.deleted, isEmpty);

      await tap(tester, find.byTooltip('Delete'));
      await tap(tester, find.widgetWithText(TextButton, 'Delete'));
      expect(h.cards.deleted, hasLength(2));
      expect(h.pushes, 1);
      expect(card(0), findsNothing);
      expect(card(1), findsOneWidget);
      expect(card(2), findsNothing);
      expect(find.textContaining('selected'), findsNothing);
    });

    testWidgets('all of them includes those not loaded, but no sub-decks', (
      tester,
    ) async {
      final h = await _pumpDeckList(tester, cards: 120);
      await _openDeck(tester);
      expect(h.loadedCards, 50);

      await startWith(tester, card(0));
      await tap(tester, find.byTooltip('Select all'));
      expect(find.text('120 selected'), findsOneWidget);

      await moveTo(tester, _child);
      expect(h.cards.frontsIn(_deck), isEmpty);
      expect(h.cards.frontsIn(_child), hasLength(120));
      expect(h.pushes, 1);
      expect(find.text('Moved 120 cards'), findsOneWidget);
      expect(find.textContaining('selected'), findsNothing);
      await settleToasts(tester);
    });

    testWidgets('collects from several searches', (tester) async {
      final h = await _pumpDeckList(tester, cards: 120);
      await _openDeck(tester);
      await tap(tester, find.byTooltip('Search cards'));
      Future<void> search(String text) async {
        await tester.enterText(find.byType(TextField), text);
        await tester.pumpAndSettle();
      }

      await search('card 117');
      await startWith(tester, card(117));
      await search('card 11');
      await tap(tester, find.byTooltip('Select all'));
      expect(find.text('11 selected'), findsOneWidget, reason: '11, 110–119');
      await search('食べ');
      await tap(tester, find.textContaining('食べる'));
      expect(find.text('12 selected'), findsOneWidget);

      await moveTo(tester, _child);
      expect(h.cards.frontsIn(_child), [
        'card 11',
        for (var i = 110; i < 120; i++) 'card $i',
      ]);
      expect(
        find.text('Moved 11 cards'),
        findsOneWidget,
        reason: 'one was there already',
      );
      await settleToasts(tester);
    });

    testWidgets('keeps them ticked if moving fails', (tester) async {
      final h = await _pumpDeckList(tester);
      h.cards.failToMove = true;
      await _openDeck(tester);
      await startWith(tester, card(0));

      await moveTo(tester, _child);

      expect(find.textContaining('disk full'), findsOneWidget);
      expect(find.text('1 selected'), findsOneWidget);
      await settleToasts(tester);
    });

    testWidgets('a stray tap goes nowhere', (tester) async {
      final h = await _pumpDeckList(tester);
      h.decks.due = 1;
      await _openDeck(tester);
      await startWith(tester, card(0));

      expect(find.byType(SpeedDialFab), findsNothing);
      for (final text in ['Verbs', 'Home', 'Study']) {
        await tester.tap(find.text(text), warnIfMissed: false);
        await tester.pumpAndSettle();
      }

      expect(find.text('1 selected'), findsOneWidget);
    });

    testWidgets('back, close, or unticking the last one ends it', (
      tester,
    ) async {
      await _pumpDeckList(tester);
      await _openDeck(tester);

      for (final end in [
        () => tester.binding.handlePopRoute(),
        () => tester.tap(find.byTooltip('Stop selecting')),
        () => tester.tap(card(0)),
      ]) {
        await startWith(tester, card(0));
        expect(find.text('1 selected'), findsOneWidget);
        await end();
        await tester.pumpAndSettle();
        expect(find.textContaining('selected'), findsNothing);
        expect(find.byType(DeckDetailScreen), findsOneWidget);
        expect(find.byType(SpeedDialFab), findsOneWidget);
      }

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(DeckDetailScreen), findsNothing);
    });
  });

  testWidgets('a reload keeps a long list and its place', (tester) async {
    final h = await _pumpDeckList(tester, cards: 120);
    await _openDeck(tester);
    await _scrollToSecondPage(tester);
    await tester.pumpAndSettle();
    expect(h.loadedCards, 100);
    double offset() => tester
        .widget<CustomScrollView>(find.byType(CustomScrollView))
        .controller!
        .offset;
    final before = offset();
    expect(before, greaterThan(0));

    await _leaveAndReturn(tester);
    expect(h.loadedCards, 100);
    expect(offset(), before);

    final hold = h.decks.holdCounts = Completer<void>();
    h.finishSync();
    await tester.pump();
    await tester.pump();
    expect(find.byType(CustomScrollView), findsOneWidget, reason: 'no flash');
    hold.complete();
    await tester.pumpAndSettle();
    expect(h.loadedCards, 100);
    expect(offset(), before);
  });

  testWidgets('closing a deck while more cards load is safe', (tester) async {
    final h = await _pumpDeckList(tester, cards: 120);
    await _openDeck(tester);
    final hold = h.cards.holdNextPage = Completer<void>();
    await _scrollToSecondPage(tester);
    await tester.pageBack();
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(DeckDetailScreen), findsNothing);

    hold.complete();
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });

  group('deleting tells the other devices', () {
    Future<void> deleteFromMenu(WidgetTester tester, Finder item) async {
      await tester.longPress(item);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, 'Delete'));
      await tester.pumpAndSettle();
    }

    testWidgets('a deck, from its own page', (tester) async {
      final h = await _pumpDeckList(tester);
      await _openDeck(tester);

      await tester.tap(find.byIcon(Icons.delete_outline));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, 'Delete'));
      await tester.pumpAndSettle();

      expect(h.decks.deleted, [_deck.deckId]);
      expect(h.pushes, 1);
      expect(find.byType(DeckListScreen), findsOneWidget);
      expect(find.text('Spanish'), findsNothing);
    });

    testWidgets('a sub-deck, from its own page, which leads to its parent', (
      tester,
    ) async {
      final h = await _pumpDeckList(tester);
      await _openDeck(tester);
      await tester.tap(find.text('Verbs'));
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.delete_outline));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, 'Delete'));
      await tester.pumpAndSettle();

      expect(h.decks.deleted, [_child.deckId]);
      expect(find.widgetWithText(AppBar, 'Spanish'), findsOneWidget);
      expect(find.text('Verbs'), findsNothing);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.byType(DeckListScreen), findsOneWidget);
    });

    testWidgets('a sub-deck, from its menu', (tester) async {
      final h = await _pumpDeckList(tester);
      await _openDeck(tester);

      await deleteFromMenu(tester, find.text('Verbs'));

      expect(h.decks.deleted, [_child.deckId]);
      expect(h.pushes, 1);
      expect(find.text('Verbs'), findsNothing);
    });

    testWidgets('a card, from its menu', (tester) async {
      final h = await _pumpDeckList(tester);
      await _openDeck(tester);

      h.decks
        ..cards = 2
        ..unstarted = 2;
      await deleteFromMenu(tester, find.textContaining('card 0'));

      expect(
        find.textContaining('2 cards  ·  0 due  ·  2 new'),
        findsOneWidget,
      );
      expect(h.cards.deleted, hasLength(1));
      expect(h.pushes, 1);
      expect(find.textContaining('card 0'), findsNothing);
    });
  });

  group(
    'the last row scrolls clear of the plus button above a phone\'s bar',
    () {
      Future<void> scrollToEnd(WidgetTester tester, Finder list) async {
        await tester.drag(list, const Offset(0, -5000));
        await tester.pumpAndSettle();
      }

      testWidgets('on home', (tester) async {
        usePhoneView(tester, size: const Size(390, 420), bottomBar: 48);
        await _pumpDeckList(tester);
        await scrollToEnd(tester, find.byType(CustomScrollView));

        expect(
          tester.getRect(find.byType(DeckCard)).bottom,
          lessThanOrEqualTo(
            tester.getRect(find.byType(FloatingActionButton)).top,
          ),
        );
      });

      testWidgets('in a deck, and in its search results', (tester) async {
        usePhoneView(tester, bottomBar: 48);
        await _pumpDeckList(tester, cards: 30);
        await _openDeck(tester);
        final button = tester.getRect(find.byType(SpeedDialFab)).top;
        double lastRow() =>
            tester.getRect(find.byType(CardTableRow).last).bottom;

        await scrollToEnd(tester, find.byType(CustomScrollView));
        expect(find.text('card 29'), findsOneWidget);
        expect(lastRow(), lessThanOrEqualTo(button));

        await tester.tap(find.byTooltip('Search cards'));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField), 'card');
        await tester.pumpAndSettle();
        await scrollToEnd(tester, find.byType(ListView));
        expect(find.text('card 29'), findsOneWidget);
        expect(lastRow(), lessThanOrEqualTo(button));
      });
    },
  );

  group('the plus button stays in place while a phone\'s keyboard closes', () {
    /// Where the button is at each step of the keyboard sliding away. The
    /// bottom bar only counts as covered while the keyboard is taller.
    Future<Set<Rect>> positionsWhileClosing(
      WidgetTester tester,
      Finder button,
    ) async {
      final positions = <Rect>{};
      for (final keyboard in [300.0, 100.0, 20.0, 1.0, 0.0]) {
        tester.view
          ..viewInsets = FakeViewPadding(bottom: keyboard)
          ..padding = FakeViewPadding(top: 24, bottom: max(0, 48 - keyboard));
        await tester.pump();
        positions.add(tester.getRect(button));
      }
      return positions;
    }

    testWidgets('after canceling a new deck on home', (tester) async {
      usePhoneView(tester, bottomBar: 48);
      await _pumpDeckList(tester);
      final button = find.byType(FloatingActionButton);
      final place = tester.getRect(button);

      await tester.tap(button);
      await tester.pumpAndSettle();
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      expect(await positionsWhileClosing(tester, button), {place});
    });

    testWidgets('after leaving the card editor', (tester) async {
      usePhoneView(tester, bottomBar: 48);
      await _pumpDeckList(tester);
      await _openDeck(tester);
      final button = find.byType(SpeedDialFab);
      final place = tester.getRect(button);

      await tester.tap(find.byIcon(Icons.add));
      await tester.pumpAndSettle();
      await tester.tap(find.text('New Card'));
      await tester.pumpAndSettle();
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      await tester.pumpAndSettle();
      tester.element(find.textContaining('Editing in')).pop();
      await tester.pumpAndSettle();

      expect(await positionsWhileClosing(tester, button), {place});
    });

    testWidgets('after searching in a deck, whose results end above it', (
      tester,
    ) async {
      usePhoneView(tester, bottomBar: 48);
      await _pumpDeckList(tester, cards: 30);
      await _openDeck(tester);
      final button = find.byType(SpeedDialFab);
      final place = tester.getRect(button);

      await tester.tap(find.byTooltip('Search cards'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'card');
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      await tester.pumpAndSettle();
      expect(tester.getRect(find.byType(ListView)).bottom, 844 - 300);

      expect(await positionsWhileClosing(tester, button), {place});
    });
  });
}
