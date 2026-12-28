import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lapse/features/cards/data/card_repository_provider.dart';
import 'package:lapse/features/cards/domain/flashcard.dart';
import 'package:lapse/features/cards/presentation/models/card_browser_filters.dart';
import 'package:lapse/features/cards/presentation/providers/card_browser_provider.dart';

class _FakeCardRepository extends CardRepository {
  _FakeCardRepository(this._cards);

  final List<Flashcard> _cards;

  @override
  Future<List<Flashcard>> getAllCards() async => [..._cards];
}

/// A card whose every sortable value grows with [rank].
Flashcard _card(int rank, {String? front}) {
  final date = DateTime.utc(2026, 1, rank);
  return Flashcard(
    cardId: 'card-$rank',
    deckId: 'd1',
    front: front ?? '$rank',
    back: 'back',
    createdAt: date,
    updatedAt: date,
    dueDate: date,
    stability: rank.toDouble(),
    difficulty: rank.toDouble(),
    elapsedDays: 0,
    scheduledDays: 0,
    reps: rank,
    lapses: 0,
    lastReview: date,
    cardState: CardState.review,
  );
}

void main() {
  Future<List<String>> frontsOf(
    List<Flashcard> cards,
    CardBrowserFilters filters,
  ) async {
    final container = ProviderContainer(
      overrides: [
        cardRepositoryProvider.overrideWith(
          (ref) => _FakeCardRepository(cards),
        ),
      ],
    );
    addTearDown(container.dispose);
    container.listen(filteredCardsProvider(filters), (_, _) {});
    final found = await container.read(filteredCardsProvider(filters).future);
    return [for (final card in found) card.front];
  }

  Future<List<String>> sorted(CardBrowserFilters filters) =>
      frontsOf([_card(2), _card(3), _card(1)], filters);

  for (final field in CardSortBy.values) {
    test('${field.label} sorts the way the order says', () async {
      final ascending = CardBrowserFilters(sortBy: field);

      expect(await sorted(ascending), ['1', '2', '3']);
      expect(await sorted(ascending.copyWith(sortAscending: false)), [
        '3',
        '2',
        '1',
      ]);
    });
  }

  test('a field starts in its most useful order', () {
    const filters = CardBrowserFilters();

    final created = filters.sortedBy(CardSortBy.created);
    expect(created.sortBy, CardSortBy.created);
    expect(created.sortAscending, isFalse, reason: 'newest first');
    expect(created.sortedBy(CardSortBy.dueDate).sortAscending, isTrue);
  });

  test('picking the current field again keeps its order', () {
    const oldestFirst = CardBrowserFilters(sortBy: CardSortBy.created);

    expect(oldestFirst.sortedBy(CardSortBy.created), oldestFirst);
  });

  test('search ignores furigana, in cards and in what is typed', () async {
    final cards = [_card(1, front: '食[た]べる'), _card(2, front: '飲[の]む')];

    for (final query in ['食べる', '食[た]べる', '食べ']) {
      expect(await frontsOf(cards, CardBrowserFilters(searchQuery: query)), [
        '食[た]べる',
      ], reason: query);
    }
  });

  test('picking several tags finds cards that have all of them', () async {
    final cards = [
      _card(1).copyWith(tags: ['verb', 'n5']),
      _card(2).copyWith(tags: ['Verb']),
      _card(3),
    ];

    Future<List<String>> tagged(List<String> tags) =>
        frontsOf(cards, CardBrowserFilters(tags: tags));
    expect(await tagged(['verb']), ['1', '2']);
    expect(await tagged(['verb', 'n5']), ['1']);
    expect(await tagged([]), ['1', '2', '3']);
  });

  test('a tag also finds cards with tags inside it', () async {
    final cards = [
      _card(1).copyWith(tags: ['japanese/people/family']),
      _card(2).copyWith(tags: ['japanese/animals']),
      _card(3).copyWith(tags: ['spanish/animals']),
    ];

    Future<List<String>> tagged(List<String> tags) =>
        frontsOf(cards, CardBrowserFilters(tags: tags));
    expect(await tagged(['japanese']), ['1', '2']);
    expect(await tagged(['japanese/people']), ['1']);
  });

  group('picking nested tags', () {
    const all = ['a', 'a/b', 'a/b/c', 'a/d', 'e', 'e/f'];

    test('offers one level at a time', () {
      List<String> offered(List<String> tags) =>
          CardBrowserFilters(tags: tags).tagsToOffer(all);
      expect(offered([]), ['a', 'e']);
      expect(offered(['a']), ['a', 'a/b', 'a/d', 'e']);
      expect(offered(['a/b']), ['a', 'a/b', 'a/b/c', 'a/d', 'e']);
      expect(offered(['a/b/c']), ['a', 'a/b', 'a/b/c', 'a/d', 'e']);
    });

    test('keeps only one tag of a path, and tags beside it', () {
      List<String> pick(List<String> tags, String tag, {bool on = true}) =>
          CardBrowserFilters(tags: tags).withTag(tag, selected: on).tags;
      expect(pick(['a', 'e'], 'a/b'), ['e', 'a/b']);
      expect(pick(['a/b/c'], 'a'), ['a']);
      expect(pick(['a/b'], 'a/d'), ['a/b', 'a/d']);
      expect(pick(['a/b', 'e'], 'a/b', on: false), ['e']);
    });
  });
}
