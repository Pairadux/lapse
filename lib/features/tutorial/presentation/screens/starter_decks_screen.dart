import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lapse/core/sync/sync_service.dart';
import 'package:lapse/core/theme/app_colors.dart';
import 'package:lapse/core/theme/spacing.dart';
import 'package:lapse/core/utils/count_label.dart';
import 'package:lapse/core/widgets/app_loading_indicator.dart';
import 'package:lapse/core/widgets/app_scaffold.dart';
import 'package:lapse/core/widgets/app_snack_bar.dart';
import 'package:lapse/features/cards/domain/furigana.dart';
import 'package:lapse/features/decks/presentation/providers/deck_detail_provider.dart';
import 'package:lapse/features/decks/presentation/providers/deck_list_provider.dart';
import 'package:lapse/features/import_export/data/import_service_provider.dart';
import 'package:lapse/features/tutorial/presentation/providers/starter_decks_provider.dart';
import 'package:material_ui/material_ui.dart';

/// Adds any of the decks the app comes with. They're ordinary decks from then
/// on. Pops with true if it added some.
class StarterDecksScreen extends ConsumerStatefulWidget {
  const StarterDecksScreen({super.key});

  @override
  ConsumerState<StarterDecksScreen> createState() => _StarterDecksScreenState();
}

class _StarterDecksScreenState extends ConsumerState<StarterDecksScreen> {
  /// How many of a deck's cards its entry names.
  static const _examples = 3;

  final _chosen = <String>{};
  bool _isAdding = false;

  Future<void> _add(Map<String, List<CardData>> decks) async {
    setState(() => _isAdding = true);
    try {
      final service = ref.read(deckImportServiceProvider);
      final plan = await service.plan((
        cards: [for (final name in _chosen) ...?decks[name]],
        skipped: const [],
      ), skipDuplicates: true);
      final count = await service.commit(plan);
      ref.invalidate(deckListProvider);
      ref.invalidate(deckDetailProvider);
      ref.read(syncServiceProvider.notifier).schedulePush();
      if (!mounted) return;
      AppSnackBar.show(
        context,
        count == 0
            ? 'You already have these cards'
            : 'Added ${countLabel(count, 'card')}',
      );
      context.pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _isAdding = false);
      AppSnackBar.show(context, "Couldn't add the decks: $e");
    }
  }

  @override
  Widget build(BuildContext context) => AppScaffold(
    title: 'Starter decks',
    showBackButton: true,
    showSettingsButton: false,
    body: ref
        .watch(starterDecksProvider)
        .when(
          loading: () => const AppLoadingIndicator(),
          error: (e, _) => Center(child: Text("Couldn't load the decks: $e")),
          data: _buildDecks,
        ),
  );

  Widget _buildDecks(Map<String, List<CardData>> decks) => SafeArea(
    top: false,
    child: Center(
      child: ConstrainedBox(
        // As wide as the page that leads here.
        constraints: const BoxConstraints(maxWidth: 560),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(Spacing.lg),
                children: [
                  for (final MapEntry(key: name, value: cards) in decks.entries)
                    _buildDeck(name, cards),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(Spacing.lg),
              child: ElevatedButton(
                onPressed: _chosen.isEmpty || _isAdding
                    ? null
                    : () => _add(decks),
                child: Text(
                  _chosen.isEmpty
                      ? 'Pick as many as you like'
                      : 'Add ${countLabel(_chosen.length, 'deck')}',
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _buildDeck(String name, List<CardData> cards) {
    final examples = cards
        .take(_examples)
        .map((card) => withoutFurigana(card.front))
        .join(' · ');
    return Card(
      margin: const EdgeInsets.only(bottom: Spacing.md),
      clipBehavior: Clip.antiAlias,
      child: CheckboxListTile(
        contentPadding: const EdgeInsets.symmetric(
          horizontal: Spacing.lg,
          vertical: Spacing.sm,
        ),
        title: Text(name),
        subtitle: Text(
          '${countLabel(cards.length, 'card')}: $examples',
          style: const TextStyle(color: AppColors.textSecondary),
        ),
        value: _chosen.contains(name),
        onChanged: _isAdding
            ? null
            : (isChosen) => setState(
                () => isChosen! ? _chosen.add(name) : _chosen.remove(name),
              ),
      ),
    );
  }
}
