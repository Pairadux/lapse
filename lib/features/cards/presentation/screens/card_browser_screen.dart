import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lapse/core/routing/routes.dart';
import 'package:lapse/core/theme/spacing.dart';
import 'package:lapse/core/widgets/context_menu_region.dart';
import 'package:lapse/core/widgets/empty_state_widget.dart';
import 'package:lapse/core/widgets/app_loading_indicator.dart';
import 'package:lapse/features/cards/domain/flashcard.dart';
import 'package:lapse/features/cards/presentation/card_actions.dart';
import 'package:lapse/features/cards/presentation/models/card_browser_filters.dart';
import 'package:lapse/features/cards/presentation/models/card_selection.dart';
import 'package:lapse/features/cards/presentation/providers/all_tags_provider.dart';
import 'package:lapse/features/cards/presentation/providers/card_browser_provider.dart';
import 'package:lapse/features/cards/presentation/widgets/card_browser_filter_panel.dart';
import 'package:lapse/features/cards/presentation/widgets/card_search_field.dart';
import 'package:lapse/features/cards/presentation/widgets/card_selection_bar.dart';
import 'package:lapse/features/cards/presentation/widgets/card_table.dart';
import 'package:lapse/features/decks/presentation/providers/deck_list_provider.dart';
import 'package:lapse/features/decks/presentation/providers/deck_paths_provider.dart';
import 'package:lapse/core/utils/count_label.dart';

class CardBrowserScreen extends ConsumerStatefulWidget {
  const CardBrowserScreen({super.key});

  @override
  ConsumerState<CardBrowserScreen> createState() => _CardBrowserScreenState();
}

class _CardBrowserScreenState extends ConsumerState<CardBrowserScreen> {
  final _searchController = TextEditingController();
  bool _showFilters = false;
  CardSelection _selection = const CardSelection();

  late CardBrowserFilters _filters;

  @override
  void initState() {
    super.initState();
    _filters = const CardBrowserFilters();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _updateFilters(CardBrowserFilters newFilters) {
    setState(() {
      _filters = newFilters;
    });
  }

  void _select(CardSelection selection) =>
      setState(() => _selection = selection);

  void _stopSelecting() => _select(const CardSelection());

  Future<void> _openCard(Flashcard card) async {
    await context.push(Routes.cardPath(card.deckId, card.cardId), extra: card);
    if (!mounted) return;
    ref.invalidate(filteredCardsProvider);
    ref.invalidate(allTagsProvider);
  }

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

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_selection.isActive,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) _stopSelecting();
    },
    child: _buildScaffold(context),
  );

  Widget _buildScaffold(BuildContext context) {
    final filteredCards = ref.watch(filteredCardsProvider(_filters));
    final decksAsync = ref.watch(deckListProvider);

    return Scaffold(
      appBar: _selection.isActive
          ? CardSelectionBar(
              selection: _selection,
              onSelectAll: switch (filteredCards.value) {
                null => null,
                final cards => () => _select(_selection.addAll(cards)),
              },
              onClose: _stopSelecting,
            )
          : AppBar(title: const Text('All Cards')),
      body: Column(
        children: [
          CardSearchField(
            controller: _searchController,
            onChanged: (value) =>
                _updateFilters(_filters.copyWith(searchQuery: value)),
          ),

          // Filter toggle + card count with summary
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Spacing.md),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: filteredCards.when(
                    data: (cards) {
                      final summary = decksAsync.when(
                        loading: () => _buildFilterSummary(null),
                        error: (_, _) => _buildFilterSummary(null),
                        data: (list) {
                          final decks = list.decks;
                          String? deckName;
                          if (_filters.selectedDeckId != null) {
                            deckName = decks
                                .firstWhere(
                                  (d) =>
                                      d.deck.deckId == _filters.selectedDeckId,
                                  orElse: () => decks.first,
                                )
                                .deck
                                .deckName;
                          }
                          return _buildFilterSummary(deckName);
                        },
                      );
                      final suffix = summary.isNotEmpty ? ' ($summary)' : '';
                      return Text(
                        '${countLabel(cards.length, 'card')}$suffix',
                        style: Theme.of(context).textTheme.bodySmall,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      );
                    },
                    loading: () => Text(
                      '... cards',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    error: (_, _) => Text(
                      '0 cards',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Sort/Filter',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    IconButton(
                      icon: Icon(
                        _showFilters ? Icons.expand_less : Icons.expand_more,
                      ),
                      onPressed: () =>
                          setState(() => _showFilters = !_showFilters),
                      tooltip: 'Toggle filters',
                    ),
                  ],
                ),
              ],
            ),
          ),

          // Filter panel (collapsible)
          if (_showFilters)
            CardBrowserFilterPanel(
              filters: _filters,
              onFiltersChanged: _updateFilters,
            ),

          // Cards list
          Expanded(
            child: filteredCards.when(
              loading: () => const Center(child: AppLoadingIndicator()),
              error: (error, st) => Center(
                child: Padding(
                  padding: const EdgeInsets.all(Spacing.lg),
                  child: Text('Error: $error'),
                ),
              ),
              data: (cards) {
                if (cards.isEmpty) {
                  return Center(
                    child: EmptyStateWidget(
                      icon: Icons.style_outlined,
                      title: 'No cards found',
                      subtitle: _buildEmptySubtitle(),
                      actionLabel: 'Clear filters',
                      onAction: () {
                        _searchController.clear();
                        _updateFilters(const CardBrowserFilters());
                      },
                    ),
                  );
                }

                return _buildTable(cards);
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTable(List<Flashcard> cards) {
    final deckPaths = ref.watch(deckPathsProvider).value ?? const {};
    final selecting = _selection.isActive;
    return Column(
      children: [
        CardTableHeader(selecting: selecting, showDeck: true),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.only(bottom: Spacing.sm + 80),
            itemCount: cards.length,
            itemBuilder: (context, index) {
              final card = cards[index];
              return ContextMenuRegion(
                menuItems: cardMenuItems,
                onAction: selecting
                    ? null
                    : (CardAction action) => _handleCardAction(card, action),
                child: CardTableRow(
                  card: card,
                  index: index,
                  deckPath: deckPaths[card.deckId] ?? '',
                  selected: _selection.stateOf(card),
                  onTap: () => selecting
                      ? _select(_selection.toggle(card))
                      : _openCard(card),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  String _buildEmptySubtitle() {
    if (_filters.searchQuery.isNotEmpty) {
      return 'Try adjusting your search query';
    }
    if (_filters.selectedDeckId != null) {
      return 'This deck has no cards';
    }
    if (_filters.cardState != CardStateFilter.all) {
      return 'No cards in this state';
    }
    if (_filters.tags.isNotEmpty) {
      return 'No card has all of these tags';
    }
    return 'Create your first deck to get started';
  }

  String _buildFilterSummary(String? deckName) {
    final parts = <String>[];

    if (_filters.selectedDeckId != null && deckName != null) {
      parts.add(deckName);
    } else if (_filters.selectedDeckId == null) {
      parts.add('All Decks');
    }

    if (_filters.sortBy != CardSortBy.dueDate) {
      parts.add(_filters.sortBy.label);
    }

    if (_filters.cardState != CardStateFilter.all) {
      parts.add(_filters.cardState.label);
    }

    parts.addAll(_filters.tags);

    if (_filters.sortBy != CardSortBy.dueDate) {
      parts.add(_filters.sortAscending ? 'ascending' : 'descending');
    } else if (!_filters.sortAscending) {
      parts.add('descending');
    }

    return parts.join(', ');
  }
}
