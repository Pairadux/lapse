import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lapse/core/routing/route_observer.dart';
import 'package:lapse/core/routing/routes.dart';
import 'package:lapse/core/sync/sync_service.dart';
import 'package:lapse/core/theme/app_colors.dart';
import 'package:lapse/core/theme/spacing.dart';
import 'package:lapse/core/widgets/app_snack_bar.dart';
import 'package:lapse/core/widgets/confirm_dialog.dart';
import 'package:lapse/core/widgets/context_menu_region.dart';
import 'package:lapse/core/widgets/deck_picker_dialog.dart';
import 'package:lapse/core/widgets/empty_state_widget.dart';
import 'package:lapse/core/widgets/app_loading_indicator.dart';
import 'package:lapse/features/cards/data/card_repository_provider.dart';
import 'package:lapse/features/cards/domain/card_search.dart';
import 'package:lapse/features/cards/domain/flashcard.dart';
import 'package:lapse/features/cards/domain/furigana.dart';
import 'package:lapse/features/cards/presentation/card_actions.dart';
import 'package:lapse/features/cards/presentation/models/card_selection.dart';
import 'package:lapse/features/cards/presentation/widgets/card_row_end.dart';
import 'package:lapse/features/cards/presentation/widgets/card_search_field.dart';
import 'package:lapse/features/cards/presentation/widgets/card_selection_bar.dart';
import 'package:lapse/features/decks/data/deck_repository_provider.dart';
import 'package:lapse/features/decks/domain/deck.dart';
import 'package:lapse/core/widgets/speed_dial_fab.dart';
import 'package:lapse/features/decks/presentation/deck_menu.dart';
import 'package:lapse/features/decks/presentation/providers/deck_cards_provider.dart';
import 'package:lapse/features/decks/presentation/providers/deck_detail_provider.dart';
import 'package:lapse/features/decks/presentation/providers/deck_detail_state.dart';
import 'package:lapse/features/decks/presentation/providers/deck_list_provider.dart';
import 'package:lapse/features/decks/presentation/widgets/deck_card.dart';
import 'package:lapse/features/decks/presentation/widgets/study_summary_row.dart';
import 'package:lapse/features/study/presentation/start_study.dart';

class DeckDetailScreen extends ConsumerStatefulWidget {
  final String deckId;
  final Deck? deck;
  final List<Deck>? initialAncestors;
  final int? initialCardCount;
  final int? initialDueCount;
  final int? initialNewCount;

  const DeckDetailScreen({
    super.key,
    required this.deckId,
    this.deck,
    this.initialAncestors,
    this.initialCardCount,
    this.initialDueCount,
    this.initialNewCount,
  });

  @override
  ConsumerState<DeckDetailScreen> createState() => _DeckDetailScreenState();
}

class _DeckDetailScreenState extends ConsumerState<DeckDetailScreen>
    with RouteAware {
  final ScrollController _breadcrumbScrollController = ScrollController();
  final ScrollController _cardsScrollController = ScrollController();
  final TextEditingController _searchController = TextEditingController();
  bool _isSearching = false;
  CardSelection _selection = const CardSelection();

  @override
  void initState() {
    super.initState();
    _cardsScrollController.addListener(_onCardsScroll);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route is PageRoute) {
      routeObserver.subscribe(this, route);
    }
  }

  @override
  void dispose() {
    routeObserver.unsubscribe(this);
    _breadcrumbScrollController.dispose();
    _cardsScrollController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  /// Invalidate the provider when returning from a child route so we pick up
  /// any changes (card edits, new sub-decks, study session results, etc.).
  @override
  void didPopNext() {
    ref.invalidate(deckDetailProvider(widget.deckId));
  }

  void _onCardsScroll() {
    if (!_cardsScrollController.hasClients) return;

    const loadMoreThreshold = 320.0;
    final extentAfter = _cardsScrollController.position.extentAfter;
    if (extentAfter > loadMoreThreshold) return;

    final detail = ref.read(deckDetailProvider(widget.deckId)).asData?.value;
    if (detail == null || !detail.hasMoreCards || detail.isLoadingMoreCards) {
      return;
    }

    ref.read(deckDetailProvider(widget.deckId).notifier).loadMoreCards();
  }

  // ── Navigation helpers ──────────────────────────────────────────

  /// Rebuild the navigation stack to match the deck hierarchy.
  /// Stack becomes: home → ancestorChain[0] → ... → target.
  void _navigateWithAncestorStack(List<Deck> ancestorChain, Deck? target) {
    context.go(Routes.home);
    for (var i = 0; i < ancestorChain.length; i++) {
      context.push(
        Routes.deckPath(ancestorChain[i].deckId),
        extra: {
          'deck': ancestorChain[i],
          'ancestors': ancestorChain.sublist(0, i),
        },
      );
    }
    if (target != null) {
      context.push(
        Routes.deckPath(target.deckId),
        extra: {'deck': target, 'ancestors': ancestorChain},
      );
    }
  }

  // ── Actions ─────────────────────────────────────────────────────

  void _toggleSearch() => setState(() {
    _isSearching = !_isSearching;
    _searchController.clear();
  });

  Future<void> _study(DeckDetailState detail) => startStudy(
    context,
    ref,
    deckId: widget.deckId,
    name: detail.deck.deckName,
  );

  Future<void> _deleteDeck(DeckDetailState detail) async {
    final confirmed = await ConfirmDialog.show(
      context: context,
      title: 'Delete deck?',
      message: 'This will delete "${detail.deck.deckName}" and all its cards.',
      confirmLabel: 'Delete',
      isDestructive: true,
    );
    if (!confirmed || !mounted) return;
    final sync = ref.read(syncServiceProvider.notifier);
    await ref.read(deckRepositoryProvider).delete(widget.deckId);
    sync.schedulePush();
    if (!mounted) return;
    ref.invalidate(deckListProvider);
    if (detail.ancestors.isNotEmpty) {
      _navigateWithAncestorStack(
        detail.ancestors.sublist(0, detail.ancestors.length - 1),
        detail.ancestors.last,
      );
    } else {
      context.go(Routes.home);
    }
  }

  Future<void> _handleDeckContextAction(Deck deck, DeckAction action) async {
    try {
      switch (action) {
        case DeckAction.edit:
          context.push(Routes.deckEditPath(deck.deckId), extra: deck);
          break;
        case DeckAction.delete:
          final confirmed = await ConfirmDialog.show(
            context: context,
            title: 'Delete deck?',
            message: 'This will delete "${deck.deckName}" and all its cards.',
            confirmLabel: 'Delete',
            isDestructive: true,
          );
          if (!confirmed || !mounted) return;
          await ref
              .read(deckDetailProvider(widget.deckId).notifier)
              .deleteChildDeck(deck.deckId);
          break;
        case DeckAction.move:
          final deckRepo = ref.read(deckRepositoryProvider);
          final allDecks = await deckRepo.getAll();
          final excludeIds = (await deckRepo.getDescendantIds(
            deck.deckId,
          )).toSet();

          if (!mounted) return;
          final targetId = await DeckPickerDialog.show(
            context: context,
            decks: allDecks,
            excludeIds: excludeIds,
            currentParentId: deck.parentId,
            title: 'Move to',
            confirmLabel: 'Move',
          );
          if (targetId == null || !mounted) return;

          final newParentId = targetId.isEmpty ? null : targetId;
          if (newParentId == deck.parentId) return;

          final nameConflict = await deckRepo.nameExistsAtLevel(
            name: deck.deckName,
            parentId: newParentId,
            excludeDeckId: deck.deckId,
          );
          if (nameConflict) {
            if (!mounted) return;
            AppSnackBar.show(
              context,
              'A deck named "${deck.deckName}" already exists there',
            );
            return;
          }

          await ref
              .read(deckDetailProvider(widget.deckId).notifier)
              .moveChildDeck(deck.deckId, newParentId);
          if (!mounted) return;
          AppSnackBar.show(context, 'Moved "${deck.deckName}"');
          break;
      }
    } catch (e) {
      if (mounted) {
        AppSnackBar.show(context, 'Action failed: $e');
      }
    }
  }

  void _openCard(Flashcard card) =>
      context.push(Routes.cardPath(card.deckId, card.cardId), extra: card);

  void _handleCardAction(Flashcard card, CardAction action) {
    switch (action) {
      case CardAction.edit:
        _openCard(card);
      case CardAction.delete:
        deleteCards(context, ref, [card]);
      case CardAction.move:
        moveCards(context, ref, [card]);
      case CardAction.select:
        _select(_selection.toggle(card));
    }
  }

  void _select(CardSelection selection) =>
      setState(() => _selection = selection);

  void _stopSelecting() => _select(const CardSelection());

  /// Ticks everything the list stands for: what the search found, or all of the
  /// deck's own cards, including those that aren't loaded yet.
  Future<void> _selectAll() async {
    final cards = _searchController.text.isEmpty
        ? await ref.read(cardRepositoryProvider).getByDeckId(widget.deckId)
        : _found(await ref.read(deckCardsProvider(widget.deckId).future));
    if (!mounted || !_selection.isActive) return;
    _select(_selection.addAll(cards));
  }

  List<Flashcard> _found(List<Flashcard> cards) =>
      cards.where(CardSearch(_searchController.text).matches).toList();

  // ── Build ───────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_selection.isActive,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) _stopSelecting();
    },
    child: _buildPage(),
  );

  Widget _buildPage() {
    final asyncDetail = ref.watch(deckDetailProvider(widget.deckId));

    return asyncDetail.when(
      // Keep showing the page while it reloads after a sync.
      skipLoadingOnReload: true,
      loading: () => _buildScaffold(
        deckName: widget.deck?.deckName ?? 'Deck',
        deck: widget.deck,
        body: widget.deck == null
            ? const AppLoadingIndicator()
            : _buildOptimisticBody(),
      ),
      error: (e, _) {
        if (e is DeckNotFoundException) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) {
              AppSnackBar.show(context, 'Deck not found');
              context.pop();
            }
          });
          return const SizedBox.shrink();
        }
        return _buildScaffold(
          deckName: 'Deck',
          body: Center(child: Text('Failed to load deck: $e')),
        );
      },
      data: (detail) => _buildScaffold(
        deckName: detail.deck.deckName,
        deck: detail.deck,
        detail: detail,
        body: _buildBody(detail),
      ),
    );
  }

  Widget _buildScaffold({
    required String deckName,
    Deck? deck,
    DeckDetailState? detail,
    required Widget body,
  }) {
    final selecting = _selection.isActive;
    return Scaffold(
      appBar: selecting
          ? CardSelectionBar(
              selection: _selection,
              onSelectAll: _selectAll,
              onClose: _stopSelecting,
            )
          : AppBar(
              title: Text(deckName),
              actions: [
                IconButton(
                  icon: Icon(_isSearching ? Icons.search_off : Icons.search),
                  tooltip: _isSearching ? 'Close search' : 'Search cards',
                  onPressed: detail == null ? null : _toggleSearch,
                ),
                IconButton(
                  icon: const Icon(Icons.edit_outlined),
                  onPressed: deck == null
                      ? null
                      : () => context.push(
                          Routes.deckEditPath(widget.deckId),
                          extra: deck,
                        ),
                ),
                IconButton(
                  icon: const Icon(Icons.delete_outline),
                  onPressed: detail == null ? null : () => _deleteDeck(detail),
                ),
              ],
            ),
      body: body,
      floatingActionButton: selecting
          ? null
          : SpeedDialFab(
              actions: [
                SpeedDialAction(
                  icon: Icons.style_outlined,
                  label: 'New Card',
                  onPressed: () =>
                      context.push(Routes.cardNewPath(widget.deckId)),
                ),
                SpeedDialAction(
                  icon: Icons.folder_outlined,
                  label: 'New Deck',
                  onPressed: () =>
                      context.push(Routes.deckNew, extra: widget.deckId),
                ),
              ],
            ),
    );
  }

  /// Shown while the provider is loading, using optimistic data from
  /// navigation extras so the header appears instantly.
  Widget _buildOptimisticBody() {
    final ancestors = widget.initialAncestors ?? [];
    return Column(
      children: [
        _buildHeader(
          ancestors: ancestors,
          deckName: widget.deck?.deckName ?? '',
          totalCardCount: widget.initialCardCount ?? 0,
          totalDueCount: widget.initialDueCount ?? 0,
          totalNewCount: widget.initialNewCount ?? 0,
          onStudy: null,
        ),
      ],
    );
  }

  Widget _buildBody(DeckDetailState detail) {
    // Loaded as soon as the search opens, to be there for the first letter.
    final searchable = _isSearching
        ? ref.watch(deckCardsProvider(widget.deckId))
        : null;
    return Column(
      children: [
        _buildHeader(
          ancestors: detail.ancestors,
          deckName: detail.deck.deckName,
          totalCardCount: detail.totalCardCount,
          totalDueCount: detail.totalDueCount,
          totalNewCount: detail.totalNewCount,
          onStudy: _selection.isActive ? null : () => _study(detail),
        ),
        if (_isSearching)
          CardSearchField(
            controller: _searchController,
            autofocus: true,
            onChanged: (_) => setState(() {}),
          ),
        Expanded(
          child: searchable == null || _searchController.text.isEmpty
              ? _buildContents(detail)
              : _buildSearchResults(searchable),
        ),
      ],
    );
  }

  Widget _buildSearchResults(AsyncValue<List<Flashcard>> searchable) {
    return searchable.when(
      // Keep showing the results while they reload after a change.
      skipLoadingOnReload: true,
      loading: () => const AppLoadingIndicator(),
      error: (e, _) => Center(child: Text('Failed to search: $e')),
      data: (cards) {
        final found = _found(cards);
        if (found.isEmpty) {
          return const EmptyStateWidget(
            icon: Icons.search_off,
            title: 'No matching cards',
          );
        }
        return ListView.builder(
          padding: const EdgeInsets.only(bottom: 80),
          itemCount: found.length,
          itemBuilder: (context, index) => _buildCardItem(found[index]),
        );
      },
    );
  }

  /// The deck's sub-decks, then its own cards.
  Widget _buildContents(DeckDetailState detail) {
    final hasChildren = detail.children.isNotEmpty;
    final hasCards = detail.cards.isNotEmpty;

    if (!hasChildren && !hasCards) {
      return const EmptyStateWidget(
        icon: Icons.style_outlined,
        title: 'No cards yet',
        subtitle: 'Tap + to add your first card',
      );
    }

    return CustomScrollView(
      controller: _cardsScrollController,
      slivers: [
        if (hasChildren) ...[
          _dimWhileSelecting(
            SliverPadding(
              padding: const EdgeInsets.symmetric(vertical: Spacing.sm),
              sliver: SliverList(
                delegate: SliverChildBuilderDelegate((context, index) {
                  final child = detail.children[index];
                  return ContextMenuRegion(
                    menuItems: deckMenuItems,
                    onAction: (action) =>
                        _handleDeckContextAction(child.deck, action),
                    child: DeckCard(
                      deck: child.deck,
                      cardCount: child.cardCount,
                      dueCount: child.dueCount,
                      newCount: child.newCount,
                      onTap: () {
                        context.push(
                          Routes.deckPath(child.deck.deckId),
                          extra: {
                            'deck': child.deck,
                            'ancestors': [...detail.ancestors, detail.deck],
                            'cardCount': child.cardCount,
                            'dueCount': child.dueCount,
                            'newCount': child.newCount,
                          },
                        );
                      },
                    ),
                  );
                }, childCount: detail.children.length),
              ),
            ),
          ),
          if (hasCards)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: Spacing.lg),
                child: Row(
                  children: [
                    const Expanded(child: Divider()),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: Spacing.md,
                      ),
                      child: Text(
                        'Cards',
                        style: Theme.of(context).textTheme.labelMedium,
                      ),
                    ),
                    const Expanded(child: Divider()),
                  ],
                ),
              ),
            ),
        ],
        if (hasCards)
          SliverPadding(
            padding: const EdgeInsets.symmetric(vertical: Spacing.sm),
            sliver: SliverList(
              delegate: SliverChildBuilderDelegate(
                (context, index) {
                  if (index < detail.cards.length) {
                    return _buildCardItem(detail.cards[index]);
                  }
                  return _buildLoadMoreIndicator(
                    isLoading: detail.isLoadingMoreCards,
                  );
                },
                childCount: detail.cards.length + (detail.hasMoreCards ? 1 : 0),
              ),
            ),
          ),
        const SliverPadding(padding: EdgeInsets.only(bottom: 80)),
      ],
    );
  }

  /// Dims [sliver] while cards are being selected, and ignores taps on it.
  Widget _dimWhileSelecting(Widget sliver) => SliverIgnorePointer(
    ignoring: _selection.isActive,
    sliver: SliverOpacity(
      opacity: _selection.isActive ? 0.5 : 1,
      sliver: sliver,
    ),
  );

  // ── Header (breadcrumb + stats) ─────────────────────────────────

  Widget _buildHeader({
    required List<Deck> ancestors,
    required String deckName,
    required int totalCardCount,
    required int totalDueCount,
    required int totalNewCount,
    required VoidCallback? onStudy,
  }) {
    return Column(
      children: [
        IgnorePointer(
          ignoring: _selection.isActive,
          child: _buildBreadcrumb(ancestors: ancestors, deckName: deckName),
        ),
        StudySummaryRow(
          cardCount: totalCardCount,
          dueCount: totalDueCount,
          newCount: totalNewCount,
          onStudy: onStudy,
        ),
      ],
    );
  }

  void _scrollBreadcrumbToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (_breadcrumbScrollController.hasClients &&
          _breadcrumbScrollController.position.hasContentDimensions) {
        _breadcrumbScrollController.jumpTo(
          _breadcrumbScrollController.position.maxScrollExtent,
        );
      }
    });
  }

  Widget _buildBreadcrumb({
    required List<Deck> ancestors,
    required String deckName,
  }) {
    _scrollBreadcrumbToEnd();
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: Spacing.lg,
        vertical: Spacing.sm,
      ),
      color: AppColors.surfaceElevated,
      child: SingleChildScrollView(
        controller: _breadcrumbScrollController,
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            _BreadcrumbItem(
              label: 'Home',
              onTap: () => context.go(Routes.home),
            ),
            for (var i = 0; i < ancestors.length; i++)
              _BreadcrumbItem(
                label: ancestors[i].deckName,
                onTap: () => _navigateWithAncestorStack(
                  ancestors.sublist(0, i),
                  ancestors[i],
                ),
              ),
            _BreadcrumbItem(label: deckName, isLast: true),
          ],
        ),
      ),
    );
  }

  Widget _buildLoadMoreIndicator({required bool isLoading}) {
    if (!isLoading) return const SizedBox.shrink();
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: Spacing.lg),
      child: AppLoadingIndicator(size: 20),
    );
  }

  Widget _buildCardItem(Flashcard card) {
    final selecting = _selection.isActive;
    final selected = _selection.stateOf(card);
    return ContextMenuRegion(
      menuItems: cardMenuItems,
      onAction: selecting
          ? null
          : (CardAction action) => _handleCardAction(card, action),
      child: Semantics(
        selected: selected,
        child: Material(
          color: selected ?? false
              ? CardRowEnd.selectedColor
              : Colors.transparent,
          child: InkWell(
            onTap: () =>
                selecting ? _select(_selection.toggle(card)) : _openCard(card),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: Spacing.lg,
                vertical: Spacing.md,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: withoutFurigana(card.front),
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                          TextSpan(
                            text: '  →  ',
                            style: Theme.of(context).textTheme.bodyMedium
                                ?.copyWith(color: AppColors.textTertiary),
                          ),
                          TextSpan(
                            text: withoutFurigana(card.back),
                            style: Theme.of(context).textTheme.bodyMedium
                                ?.copyWith(color: AppColors.textSecondary),
                          ),
                        ],
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: Spacing.sm),
                  CardRowEnd(selected: selected, size: 20),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _BreadcrumbItem extends StatelessWidget {
  final String label;
  final bool isLast;
  final VoidCallback? onTap;

  const _BreadcrumbItem({required this.label, this.isLast = false, this.onTap});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(Spacing.radiusSm),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 160),
            child: Text(
              label,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: isLast ? AppColors.textPrimary : AppColors.primary,
                fontWeight: isLast ? FontWeight.w600 : FontWeight.normal,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
        if (!isLast)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Spacing.sm),
            child: Icon(
              Icons.chevron_right,
              size: Spacing.lg,
              color: AppColors.textTertiary,
            ),
          ),
      ],
    );
  }
}
