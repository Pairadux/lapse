import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lapse/features/study/application/new_card_allowance.dart';
import 'package:lapse/features/study/data/review_repository_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// How many new cards to start per day, across all decks. Kept on this device
/// only; syncing settings is planned for later (ROADMAP, After 1.0).
final newCardLimitProvider = AsyncNotifierProvider<NewCardLimitNotifier, int>(
  NewCardLimitNotifier.new,
);

class NewCardLimitNotifier extends AsyncNotifier<int> {
  static const defaultLimit = 20;
  static const _key = 'study.new_cards_per_day';

  /// How many of the [waiting] new cards to offer on top of today's limit:
  /// another day's worth.
  static int extraNewCards({required int waiting, required int perDay}) =>
      min(waiting, perDay > 0 ? perDay : defaultLimit);

  @override
  Future<int> build() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt(_key) ?? defaultLimit;
  }

  Future<void> choose(int limit) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_key, limit);
    state = AsyncData(limit);
  }
}

final newCardAllowanceProvider = Provider<NewCardAllowance>(
  (ref) => NewCardAllowance(
    reviewRepository: ref.watch(reviewRepositoryProvider),
    perDay: ref.watch(newCardLimitProvider.future),
  ),
);
