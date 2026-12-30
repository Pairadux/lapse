import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lapse/features/import_export/domain/ai_deck_list.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// How long a list of decks this device copies for an AI.
final aiListLengthProvider =
    AsyncNotifierProvider<AiListLengthNotifier, AiListLength>(
      AiListLengthNotifier.new,
    );

class AiListLengthNotifier extends AsyncNotifier<AiListLength> {
  static const defaultLength = AiListLength.short;
  static const _key = 'import_export.ai_list_length';

  @override
  Future<AiListLength> build() async {
    final prefs = await SharedPreferences.getInstance();
    return AiListLength.values.asNameMap()[prefs.getString(_key)] ??
        defaultLength;
  }

  Future<void> choose(AiListLength length) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, length.name);
    state = AsyncData(length);
  }
}
