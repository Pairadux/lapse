import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lapse/core/routing/page_transitions.dart' show isDesktop;
import 'package:lapse/core/routing/routes.dart';
import 'package:lapse/core/theme/app_colors.dart';
import 'package:lapse/core/theme/app_theme.dart';
import 'package:lapse/core/theme/spacing.dart';
import 'package:lapse/core/utils/fab_clearance.dart';
import 'package:lapse/core/utils/wide_window.dart';
import 'package:lapse/core/widgets/app_snack_bar.dart';
import 'package:lapse/core/widgets/confirm_dialog.dart';
import 'package:lapse/core/widgets/context_menu_region.dart';
import 'package:lapse/core/widgets/deck_picker_dialog.dart';
import 'package:lapse/core/widgets/sliver_bar_extension.dart';
import 'package:lapse/core/sync/sync_attention_provider.dart';
import 'package:lapse/core/sync/sync_service.dart';
import 'package:lapse/features/decks/data/deck_repository_provider.dart';
import 'package:lapse/core/widgets/app_drawer.dart';
import 'package:lapse/features/decks/domain/deck.dart';
import 'package:lapse/features/decks/domain/deck_with_counts.dart';
import 'package:lapse/features/decks/presentation/deck_menu.dart';
import 'package:lapse/features/decks/presentation/providers/deck_detail_provider.dart';
import 'package:lapse/features/decks/presentation/providers/deck_list_provider.dart';
import 'package:lapse/features/decks/presentation/providers/home_provider.dart';
import 'package:lapse/features/decks/presentation/widgets/deck_card.dart';
import 'package:lapse/features/decks/presentation/widgets/deck_name_dialog.dart';
import 'package:lapse/features/decks/presentation/widgets/deck_table.dart';
import 'package:lapse/features/decks/presentation/widgets/empty_deck_state.dart';
import 'package:lapse/features/decks/presentation/widgets/today_stack.dart';
import 'package:lapse/features/decks/presentation/widgets/today_strip.dart';
import 'package:lapse/features/study/presentation/start_study.dart';
import 'package:lapse/features/tutorial/presentation/providers/tutorial_offer_provider.dart';
import 'package:lapse/features/tutorial/presentation/widgets/tour_offer.dart';

class DeckListScreen extends ConsumerWidget {
  const DeckListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final home = ref.watch(homeProvider);
    final syncProblem = ref.watch(syncAttentionProvider);

    return Scaffold(
      // The keyboard is only ever for a dialog or a page on top. Making room for
      // it here would move the plus button, and under the phone's bottom bar.
      resizeToAvoidBottomInset: false,
      appBar: AppBar(
        // Today looks like part of the bar, so the bar can't change its color
        // once the decks scroll under it.
        scrolledUnderElevation: 0,
        leading: Builder(
          builder: (ctx) => IconButton(
            icon: const Icon(Icons.menu),
            onPressed: () => Scaffold.of(ctx).openDrawer(),
          ),
        ),
        title: const Text('Decks', style: AppTheme.headline),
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
        },
      ),
      body: home.when(
        // Keep showing the page while it reloads after a change.
        skipLoadingOnReload: true,
        loading: () => const SizedBox.shrink(),
        error: (e, _) => Center(child: Text('Failed to load decks: $e')),
        data: (home) => _HomeContents(home),
      ),
      floatingActionButton: FloatingActionButton(
        heroTag: 'deck_list_fab',
        onPressed: () => DeckNameDialog.create(context),
        child: const Icon(Icons.add),
      ),
    );
  }
}

class _HomeContents extends ConsumerStatefulWidget {
  final HomeState home;

  const _HomeContents(this.home);

  @override
  ConsumerState<_HomeContents> createState() => _HomeContentsState();
}

class _HomeContentsState extends ConsumerState<_HomeContents> {
  final _stackKey = GlobalKey<TodayStackState>();

  @override
  Widget build(BuildContext context) {
    final home = widget.home;
    final decks = home.list.decks;
    if (decks.isEmpty) return _buildEmpty(context);

    final strip = TodayStrip(
      today: home.today,
      stackKey: _stackKey,
      onStudy: () => _studyAll(context, ref),
      onStudyExtra: () =>
          _studyAll(context, ref, extraNewCards: home.today.extraNewCards),
    );
    if (isWideWindow(context)) {
      return Column(
        children: [
          strip,
          const DeckTableHeader(),
          Expanded(child: _buildDecks(context, ref, decks, asTable: true)),
        ],
      );
    }
    return _buildDecks(context, ref, decks, asTable: false, top: strip);
  }

  Widget _buildEmpty(BuildContext context) {
    final empty = EmptyDeckState(
      onCreateDeck: () => DeckNameDialog.create(context),
    );
    // Phones have opened the tutorial already.
    final offersTour =
        isDesktop && (ref.watch(tutorialOfferProvider).value ?? false);
    if (!offersTour) return empty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Center(child: SingleChildScrollView(child: empty)),
        ),
        Padding(
          // Beside the plus button.
          padding: const EdgeInsets.fromLTRB(
            Spacing.lg,
            Spacing.lg,
            56 + 2 * Spacing.lg,
            Spacing.lg,
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 360),
            child: const TourOffer(),
          ),
        ),
      ],
    );
  }

  Future<void> _studyAll(
    BuildContext context,
    WidgetRef ref, {
    int? extraNewCards,
  }) async {
    final returnsFrom = await startStudy(
      context,
      ref,
      deckId: null,
      name: 'All decks',
      extraNewCards: extraNewCards,
      takeOff: () => _stackKey.currentState?.takeOff(),
    );
    if (!mounted) return;
    ref.invalidate(deckListProvider);
    final stack = _stackKey.currentState;
    if (returnsFrom == null) {
      stack?.putBack();
    } else {
      stack?.flyBackFrom(returnsFrom);
    }
  }

  /// The decks, below [top] if there is one, which scrolls with them.
  Widget _buildDecks(
    BuildContext context,
    WidgetRef ref,
    List<DeckWithCounts> decks, {
    required bool asTable,
    Widget? top,
  }) => CustomScrollView(
    slivers: [
      if (top != null) SliverBarExtension(color: AppColors.surface, child: top),
      SliverPadding(
        padding: EdgeInsets.only(
          top: top == null ? 0 : Spacing.sm,
          bottom: Spacing.sm + fabClearance(context),
        ),
        sliver: SliverList.list(
          children: [
            for (final (index, item) in decks.indexed)
              ContextMenuRegion(
                menuItems: deckMenuItems,
                onAction: (action) =>
                    _handleContextAction(context, ref, item.deck, action),
                child: asTable
                    ? DeckTableRow(
                        deck: item,
                        index: index,
                        onTap: () => _openDeck(context, ref, item),
                      )
                    : DeckCard(
                        deck: item,
                        onTap: () => _openDeck(context, ref, item),
                      ),
              ),
          ],
        ),
      ),
    ],
  );

  Future<void> _openDeck(
    BuildContext context,
    WidgetRef ref,
    DeckWithCounts item,
  ) async {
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
  }

  Future<void> _handleContextAction(
    BuildContext context,
    WidgetRef ref,
    Deck deck,
    DeckAction action,
  ) async {
    try {
      switch (action) {
        case DeckAction.rename:
          await DeckNameDialog.rename(context, deck);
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
