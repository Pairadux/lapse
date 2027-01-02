import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lapse/features/decks/data/deck_repository_provider.dart';
import 'package:lapse/features/decks/domain/deck.dart';
import 'package:lapse/features/tutorial/presentation/providers/tutorial_offer_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeDeckRepository extends DeckRepository {
  List<Deck> decks = [];

  @override
  Future<List<Deck>> getAll() async => decks;
}

void main() {
  final repo = _FakeDeckRepository();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    repo.decks = [];
  });

  /// Starts the app once more.
  ProviderContainer start() {
    final container = ProviderContainer(
      overrides: [deckRepositoryProvider.overrideWithValue(repo)],
    );
    addTearDown(container.dispose);
    return container;
  }

  Future<bool> isOffered(ProviderContainer container) =>
      container.read(tutorialOfferProvider.future);

  test('someone new gets it at every start until they close it', () async {
    expect(await isOffered(start()), isTrue);
    final container = start();
    expect(await isOffered(container), isTrue);

    await container.read(tutorialOfferProvider.notifier).close();

    expect(container.read(tutorialOfferProvider).value, isFalse);
    expect(await isOffered(start()), isFalse);
  });

  test('someone with decks never does, even after deleting them', () async {
    repo.decks = [Deck.create(deckName: 'Spanish')];
    expect(await isOffered(start()), isFalse);

    repo.decks = [];
    expect(await isOffered(start()), isFalse);
  });
}
