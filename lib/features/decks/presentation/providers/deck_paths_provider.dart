import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lapse/features/decks/data/deck_repository_provider.dart';
import 'package:lapse/features/decks/domain/deck_paths.dart';
import 'package:lapse/features/decks/presentation/providers/deck_list_provider.dart';

/// Where each deck sits, by deck ID, as text to show: `Spanish › Verbs`.
///
/// It loads again whenever [deckListProvider] does, so invalidate that one
/// after changing decks.
final deckPathsProvider = FutureProvider.autoDispose<Map<String, String>>((
  ref,
) async {
  final repo = ref.watch(deckRepositoryProvider);
  await ref.watch(deckListProvider.future);
  return deckPaths(await repo.getAll(), separator: ' › ');
});
