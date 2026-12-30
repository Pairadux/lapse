import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Whether this device hides the furigana of a card's question until it's
/// turned over.
final hideFuriganaProvider = AsyncNotifierProvider<HideFuriganaNotifier, bool>(
  HideFuriganaNotifier.new,
);

class HideFuriganaNotifier extends AsyncNotifier<bool> {
  static const defaultValue = false;
  static const _key = 'cards.hide_furigana';

  @override
  Future<bool> build() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_key) ?? defaultValue;
  }

  Future<void> choose(bool hide) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_key, hide);
    state = AsyncData(hide);
  }
}
