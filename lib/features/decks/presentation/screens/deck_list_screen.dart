import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lapse/core/routing/routes.dart';
import 'package:lapse/core/theme/app_colors.dart';
import 'package:lapse/core/theme/spacing.dart';
import 'package:lapse/core/widgets/app_snack_bar.dart';
import 'package:lapse/core/widgets/confirm_dialog.dart';
import 'package:lapse/core/widgets/context_menu_region.dart';
import 'package:lapse/core/widgets/deck_picker_dialog.dart';
import 'package:lapse/core/sync/sync_attention_provider.dart';
import 'package:lapse/core/sync/sync_service.dart';
import 'package:lapse/features/cards/presentation/providers/card_list_provider.dart';
import 'package:lapse/features/decks/data/deck_repository_provider.dart';
import 'package:lapse/core/widgets/app_drawer.dart';
import 'package:lapse/features/decks/domain/deck.dart';
import 'package:lapse/features/decks/domain/deck_with_counts.dart';
import 'package:lapse/features/decks/presentation/deck_menu.dart';
import 'package:lapse/features/decks/presentation/providers/deck_detail_provider.dart';
import 'package:lapse/features/decks/presentation/providers/deck_list_provider.dart';
import 'package:lapse/features/decks/presentation/widgets/deck_card.dart';
import 'package:lapse/features/decks/presentation/widgets/empty_deck_state.dart';
import 'package:lapse/features/decks/presentation/widgets/study_summary_row.dart';
import 'package:lapse/features/study/presentation/start_study.dart';

class DeckListScreen extends ConsumerWidget {
  const DeckListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncDecks = ref.watch(deckListProvider);
    final syncProblem = ref.watch(syncAttentionProvider);

    return Scaffold(
      appBar: AppBar(
        leading: Builder(
          builder: (ctx) => IconButton(
            icon: const Icon(Icons.menu),
            onPressed: () => Scaffold.of(ctx).openDrawer(),
          ),
        ),
        title: const Text('Decks'),
        actions: [
          IconButton(
            icon: const Icon(Icons.view_list),
            tooltip: 'View all cards',
            onPressed: () => context.push(Routes.cardBrowser),
          ),
          if (syncProblem != null)
            IconButton(
              icon: const Icon(
                Icons.cloud_off_outlined,
                color: AppColors.warning,
              ),
              tooltip: syncProblem,
              onPressed: () => context.push(Routes.settings),
            ),
          IconButton(
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => context.push(Routes.settings),
          ),
        ],
      ),
      drawer: AppDrawer(
        onDataChanged: () {
          ref.invalidate(deckListProvider);
          ref.invalidate(deckDetailProvider);
          ref.invalidate(cardListProvider);
        },
      ),
      body: asyncDecks.when(
        loading: () => const SizedBox.shrink(),
        error: (e, _) => Center(child: Text('Failed to load decks: $e')),
        data: (list) => Column(
          children: [
            if (list.decks.isNotEmpty)
              StudySummaryRow(
                cardCount: list.totalCardCount,
                dueCount: list.totalDueCount,
                newCount: list.totalNewCount,
                onStudy: () async {
                  await startStudy(
                    context,
                    ref,
                    deckId: null,
                    name: 'All decks',
                  );
                  ref.invalidate(deckListProvider);
                },
              ),
            Expanded(child: _DeckList(decks: list.decks)),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton(
        heroTag: 'deck_list_fab',
        onPressed: () async {
          await context.push(Routes.deckNew);
          ref.invalidate(deckListProvider);
        },
        child: const Icon(Icons.add),
      ),
    );
  }
}

class _DeckList extends ConsumerWidget {
  final List<DeckWithCounts> decks;

  const _DeckList({required this.decks});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (decks.isEmpty) {
      return EmptyDeckState(
        onCreateDeck: () async {
          await context.push(Routes.deckNew);
          ref.invalidate(deckListProvider);
        },
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.only(bottom: Spacing.sm + 80),
      itemCount: decks.length,
      itemBuilder: (context, index) {
        final item = decks[index];
        return ContextMenuRegion(
          menuItems: deckMenuItems,
          onAction: (action) =>
              _handleContextAction(context, ref, item.deck, action),
          child: DeckCard(
            deck: item.deck,
            cardCount: item.cardCount,
            dueCount: item.dueCount,
            newCount: item.newCount,
            onTap: () async {
              await context.push(
                Routes.deckPath(item.deck.deckId),
                extra: {
                  'deck': item.deck,
                  'cardCount': item.cardCount,
                  'dueCount': item.dueCount,
                  'newCount': item.newCount,
                },
              );
              ref.invalidate(deckListProvider);
            },
          ),
        );
      },
    );
  }

  Future<void> _handleContextAction(
    BuildContext context,
    WidgetRef ref,
    Deck deck,
    DeckAction action,
  ) async {
    try {
      switch (action) {
        case DeckAction.edit:
          await context.push(Routes.deckEditPath(deck.deckId), extra: deck);
          ref.invalidate(deckListProvider);
          break;
        case DeckAction.delete:
          final confirmed = await ConfirmDialog.show(
            context: context,
            title: 'Delete deck?',
            message: 'This will delete "${deck.deckName}" and all its cards.',
            confirmLabel: 'Delete',
            isDestructive: true,
          );
          if (!confirmed || !context.mounted) return;
          await ref.read(deckListProvider.notifier).deleteDeck(deck.deckId);
          break;
        case DeckAction.move:
          final deckRepo = ref.read(deckRepositoryProvider);
          final allDecks = await deckRepo.getAll();
          final excludeIds = (await deckRepo.getDescendantIds(
            deck.deckId,
          )).toSet();

          if (!context.mounted) return;
          final targetId = await DeckPickerDialog.show(
            context: context,
            decks: allDecks,
            excludeIds: excludeIds,
            currentParentId: deck.parentId,
            title: 'Move to',
            confirmLabel: 'Move',
          );
          if (targetId == null || !context.mounted) return;

          final newParentId = targetId.isEmpty ? null : targetId;
          if (newParentId == deck.parentId) return;

          final nameConflict = await deckRepo.nameExistsAtLevel(
            name: deck.deckName,
            parentId: newParentId,
            excludeDeckId: deck.deckId,
          );
          if (nameConflict) {
            if (!context.mounted) return;
            AppSnackBar.show(
              context,
              'A deck named "${deck.deckName}" already exists there',
            );
            return;
          }

          final deckToMove = deck.copyWith(
            parentId: Optional.value(newParentId),
          );
          await deckRepo.update(deckToMove);
          ref.invalidate(deckListProvider);
          ref.read(syncServiceProvider.notifier).schedulePush();
          if (!context.mounted) return;
          AppSnackBar.show(context, 'Moved "${deck.deckName}"');
          break;
      }
    } catch (e) {
      if (context.mounted) {
        AppSnackBar.show(context, 'Action failed: $e');
      }
    }
  }
}
