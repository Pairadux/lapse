import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lapse/features/decks/data/deck_repository_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Whether someone new to the app should be shown the tutorial without asking
/// for it. Kept on this device only.
final tutorialOfferProvider =
    AsyncNotifierProvider<TutorialOfferNotifier, bool>(
      TutorialOfferNotifier.new,
    );

class TutorialOfferNotifier extends AsyncNotifier<bool> {
  static const _closedKey = 'tutorial.closed';

  @override
  Future<bool> build() async {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(_closedKey) ?? false) return false;

    // Whoever has decks knows the app, also once they delete them all.
    final decks = await ref.read(deckRepositoryProvider).getAll();
    if (decks.isEmpty) return true;
    await prefs.setBool(_closedKey, true);
    return false;
  }

  /// For once the tutorial was seen, skipped or turned down.
  Future<void> close() async {
    state = const AsyncData(false);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_closedKey, true);
  }
}
