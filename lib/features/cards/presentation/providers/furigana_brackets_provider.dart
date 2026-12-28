import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lapse/features/cards/domain/furigana_brackets.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The brackets this device types readings in.
final furiganaBracketsProvider =
    AsyncNotifierProvider<FuriganaBracketsNotifier, FuriganaBrackets>(
      FuriganaBracketsNotifier.new,
    );

class FuriganaBracketsNotifier extends AsyncNotifier<FuriganaBrackets> {
  static const defaultBrackets = FuriganaBrackets.round;
  static const _key = 'cards.furigana_brackets';

  @override
  Future<FuriganaBrackets> build() async {
    final prefs = await SharedPreferences.getInstance();
    return FuriganaBrackets.values.asNameMap()[prefs.getString(_key)] ??
        defaultBrackets;
  }

  Future<void> choose(FuriganaBrackets brackets) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, brackets.name);
    state = AsyncData(brackets);
  }
}
